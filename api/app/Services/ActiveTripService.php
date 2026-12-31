<?php

namespace App\Services;

use App\Models\ActiveTrip;
use App\Models\Driver;
use App\Models\Trip;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ActiveTripService
{
    public function __construct(private TripChargeService $charges) {}

    public function start(Driver $driver, array $data): ActiveTrip
    {
        try {
            $authorization = json_decode(Crypt::decryptString($data['fare_authorization']), true, flags: JSON_THROW_ON_ERROR);
        } catch (DecryptException|\JsonException) {
            throw ValidationException::withMessages(['fare_authorization' => 'Invalid fare authorization.']);
        }

        abort_unless(($authorization['driver_id'] ?? null) === $driver->id, 403);
        $fare = $authorization['fare'] ?? [];
        abort_unless(array_key_exists('one_drop_mmk', $fare), 422, 'Update the app to use Live Map.');

        $trip = ActiveTrip::firstOrCreate(
            ['driver_id' => $driver->id, 'client_id' => $data['client_id']],
            ['status' => 'active', 'fare_snapshot' => $fare,
                'authorized_charges' => $authorization['charges'] ?? [], 'charge_icons' => $authorization['charge_icons'] ?? [],
                'started_at' => $data['departed_at'], 'last_received_at' => now()]
        );

        abort_if($trip->fare_snapshot != $fare, 409, 'Trip authorization conflicts with the existing trip.');

        return $trip;
    }

    public function ingest(ActiveTrip $trip, array $samples, array $events, bool $replaceEvents = false): void
    {
        DB::transaction(function () use ($trip, $samples, $events, $replaceEvents) {
            $locked = ActiveTrip::lockForUpdate()->findOrFail($trip->id);
            abort_unless($locked->status === 'active', 409, 'This trip has ended.');
            $changed = false;
            foreach ($samples as $sample) {
                $record = $locked->samples()->firstOrCreate(['sequence' => $sample['sequence']], [
                    'latitude' => $sample['latitude'], 'longitude' => $sample['longitude'],
                    'accuracy_m' => $sample['accuracy_m'] ?? null, 'recorded_at' => $sample['recorded_at'],
                ]);
                if (! $record->wasRecentlyCreated) {
                    abort_if(abs($record->latitude - $sample['latitude']) > 0.0000001
                        || abs($record->longitude - $sample['longitude']) > 0.0000001, 409, 'Conflicting location sequence.');
                }
                $changed = $changed || $record->wasRecentlyCreated;
            }
            if ($replaceEvents) {
                $removed = $locked->charges()->whereNotIn('event_id', array_column($events, 'event_id'))->delete();
                $changed = $changed || $removed > 0;
            }
            foreach ($events as $event) {
                abort_if($event['fix_status'] === 'valid' && (! isset($event['latitude']) || ! isset($event['longitude'])),
                    422, 'A valid charge location requires coordinates.');
                $this->charges->authorize($locked, $event);
                $record = $locked->charges()->firstOrCreate(['event_id' => $event['event_id']], [
                    'type' => $event['type'], 'label' => $event['label'], 'amount_mmk' => $event['amount_mmk'],
                    'icon' => $event['type'] === 'one_drop' ? 'one_drop' : ($locked->charge_icons[$event['label']] ?? 'extra'),
                    'occurred_at' => $event['occurred_at'], 'latitude' => $event['latitude'] ?? null,
                    'longitude' => $event['longitude'] ?? null, 'accuracy_m' => $event['accuracy_m'] ?? null,
                    'fix_status' => $event['fix_status'],
                ]);
                abort_unless($this->charges->matches($record, $event), 409, 'Conflicting charge event.');
                $changed = $changed || $record->wasRecentlyCreated;
            }
            if ($changed) {
                $locked->update(['last_received_at' => now()]);
            }
        });
    }

    public function savedRoute(Trip $trip): array
    {
        $points = $trip->route_points ?? [];
        if ($trip->submitted_route_hash !== null) {
            return $points;
        }

        // Older completed trips can still have samples stored separately.
        $active = ActiveTrip::where('trip_id', $trip->id)->first();

        return $active ? $this->mergeRoute($active, $points, mergeNearby: false) : $points;
    }

    public function finalizeRoute(ActiveTrip $active, Trip $trip): void
    {
        $submitted = $trip->route_points ?? [];
        $trip->submitted_route_hash = $this->submittedRouteHash($submitted);
        $trip->route_points = $this->mergeRoute($active, $submitted, mergeNearby: true);
        $trip->save();
        $active->samples()->delete();
    }

    public function submittedRouteHash(array $points): string
    {
        $hash = hash_init('sha256');
        foreach ($points as $point) {
            hash_update($hash, json_encode([
                (float) $point['lat'], (float) $point['lng'], (float) $point['accuracy'],
                $point['time'], (bool) ($point['break_before'] ?? false),
            ], JSON_THROW_ON_ERROR)."\n");
        }

        return hash_final($hash);
    }

    private function mergeRoute(ActiveTrip $active, array $submitted, bool $mergeNearby): array
    {
        $live = [];
        foreach ($active->samples()->orderBy('sequence')->cursor() as $sample) {
            $live[$sample->recorded_at->timestamp] = [
                'lat' => $sample->latitude, 'lng' => $sample->longitude,
                'accuracy' => $sample->accuracy_m ?? 10,
                'time' => $sample->recorded_at->toISOString(),
            ];
        }

        $points = $live;
        foreach ($submitted as $point) {
            $second = strtotime($point['time']);
            if ($second === false || ($points[$second]['break_before'] ?? false)) {
                continue;
            }

            $covered = isset($live[$second]) || ($mergeNearby && (isset($live[$second - 1]) || isset($live[$second + 1])));
            if (! $covered || ($point['break_before'] ?? false)) {
                $points[$second] = $point;
            }
        }

        ksort($points, SORT_NUMERIC);

        return array_values($points);
    }

    public function batchRules(): array
    {
        return [
            'replace_events' => ['sometimes', 'boolean'],
            'samples' => ['sometimes', 'array', 'max:2000'],
            'samples.*.sequence' => ['required', 'integer', 'min:0'],
            'samples.*.latitude' => ['required', 'numeric', 'between:-90,90'],
            'samples.*.longitude' => ['required', 'numeric', 'between:-180,180'],
            'samples.*.accuracy_m' => ['nullable', 'numeric', 'min:0', 'max:10000'],
            'samples.*.recorded_at' => ['required', 'date'],
            'charge_events' => ['sometimes', 'array', 'max:1000'],
            'charge_events.*.event_id' => ['required', 'uuid', 'distinct'],
            'charge_events.*.type' => ['required', 'in:one_drop,extra'],
            'charge_events.*.label' => ['required', 'string', 'max:100'],
            'charge_events.*.amount_mmk' => ['required', 'integer', 'min:0', 'max:10000000'],
            'charge_events.*.occurred_at' => ['required', 'date'],
            'charge_events.*.latitude' => ['nullable', 'numeric', 'between:-90,90', 'required_with:charge_events.*.longitude'],
            'charge_events.*.longitude' => ['nullable', 'numeric', 'between:-180,180', 'required_with:charge_events.*.latitude'],
            'charge_events.*.accuracy_m' => ['nullable', 'numeric', 'min:0', 'max:10000'],
            'charge_events.*.fix_status' => ['required', 'in:valid,stale,missing'],
        ];
    }
}
