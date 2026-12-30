<?php

namespace App\Http\Controllers;

use App\Models\ActiveTrip;
use App\Models\Trip;
use App\Services\ActiveTripService;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Http;

class TripRouteController extends Controller
{
    public function __construct(private ActiveTripService $trips) {}

    public function show(Trip $trip): JsonResponse
    {
        $segments = $this->segments($this->trips->savedRoute($trip));
        $gps = array_map(
            fn (array $segment): array => array_map(fn (array $point): array => [$point['lat'], $point['lng']], $segment),
            $segments
        );
        $samples = array_map(fn (array $segment): array => array_map(
            fn (array $point): array => [
                'lat' => $point['lat'],
                'lng' => $point['lng'],
                'timestamp' => $point['timestamp'],
                'accuracy' => $point['recorded_accuracy'],
            ],
            $segment
        ), $segments);
        $result = fn (string $mode, array $lines, ?string $reason = null): JsonResponse => response()->json(['mode' => $mode, 'segments' => $lines, 'reason' => $reason, 'gps_samples' => $samples,
            'charge_events' => ActiveTrip::where('trip_id', $trip->id)->first()?->charges()->get() ?? []]);

        $url = rtrim((string) config('services.osrm.url'), '/');

        if ($url === '' || $segments === []) {
            return $result('gps', $gps, $url === '' ? 'matching_not_configured' : 'no_points');
        }

        $chunks = [];
        foreach ($segments as $segment) {
            if (count($segment) < 2) {
                return $result('gps', $gps, 'insufficient_points');
            }
            for ($offset = 0; $offset < count($segment) - 1; $offset += 99) {
                $chunks[] = array_slice($segment, $offset, 100);
            }
        }
        if (count($chunks) > 20) {
            return $result('gps', $gps, 'trace_too_long');
        }

        $roads = [];
        $deadline = microtime(true) + 12;
        foreach ($chunks as $chunk) {
            $remaining = (int) ceil($deadline - microtime(true));
            if ($remaining <= 0) {
                return $result('gps', $gps, 'matching_timeout');
            }
            $coordinates = implode(';', array_map(
                fn (array $point): string => sprintf('%.6F,%.6F', $point['lng'], $point['lat']),
                $chunk
            ));
            try {
                $response = Http::connectTimeout(2)->timeout(min(4, $remaining))
                    ->withOptions(['allow_redirects' => false])
                    ->get($url.'/match/v1/driving/'.$coordinates, [
                        'timestamps' => implode(';', array_column($chunk, 'timestamp')),
                        'radiuses' => implode(';', array_column($chunk, 'accuracy')),
                        'geometries' => 'geojson',
                        'overview' => 'full',
                    ]);
            } catch (ConnectionException) {
                return $result('gps', $gps, 'matching_unavailable');
            }

            if (! $response->successful() || $response->json('code') !== 'Ok') {
                return $result('gps', $gps, 'matching_unavailable');
            }
            $matches = $response->json('matchings');
            if (! is_array($matches) || $matches === []) {
                return $result('gps', $gps, 'no_match');
            }
            foreach ($matches as $match) {
                $coordinates = $match['geometry']['coordinates'] ?? [];
                if (($match['confidence'] ?? 0) < 0.5 || ! is_array($coordinates) || count($coordinates) < 2) {
                    return $result('gps', $gps, 'no_match');
                }
                $road = [];
                foreach ($coordinates as $coordinate) {
                    if (! is_array($coordinate) || count($coordinate) < 2 ||
                        ! is_numeric($coordinate[0]) || ! is_numeric($coordinate[1])) {
                        return $result('gps', $gps, 'no_match');
                    }
                    $road[] = [(float) $coordinate[1], (float) $coordinate[0]];
                }
                $roads[] = $road;
            }
        }

        return $result('road', $roads);
    }

    private function segments(array $points): array
    {
        $segments = [];
        $previous = null;
        foreach ($points as $point) {
            if (! isset($point['lat'], $point['lng'], $point['time']) ||
                ! is_numeric($point['lat']) || ! is_numeric($point['lng']) || ! is_string($point['time'])) {
                continue;
            }
            $timestamp = strtotime($point['time']);
            if ($timestamp === false || abs((float) $point['lat']) > 90 || abs((float) $point['lng']) > 180) {
                continue;
            }
            if ($previous !== null && $timestamp <= $previous) {
                continue;
            }
            if ($previous === null || ($point['break_before'] ?? false) || $timestamp - $previous > 60) {
                $segments[] = [];
            }
            $segments[array_key_last($segments)][] = [
                'lat' => (float) $point['lat'],
                'lng' => (float) $point['lng'],
                'timestamp' => $timestamp,
                'accuracy' => max(1, min(50, (int) ($point['accuracy'] ?? 10))),
                'recorded_accuracy' => isset($point['accuracy']) && is_numeric($point['accuracy']) ? (float) $point['accuracy'] : null,
            ];
            $previous = $timestamp;
        }

        return $segments;
    }
}
