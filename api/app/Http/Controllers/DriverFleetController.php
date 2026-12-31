<?php

namespace App\Http\Controllers;

use App\Models\Driver;
use App\Models\FarePreset;
use App\Models\FareTimeRule;
use App\Models\FleetSetting;
use App\Services\ActiveTripService;
use Carbon\CarbonImmutable;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class DriverFleetController extends Controller
{
    public function contact(): JsonResponse
    {
        return response()->json(['hotline' => FleetSetting::findOrFail(1)->hotline]);
    }

    public function history(Request $request): JsonResponse
    {
        $request->validate(['page' => ['sometimes', 'integer', 'min:1']]);
        $trips = $request->user()->trips()
            ->select(['client_id', 'started_at', 'ended_at', 'distance_m', 'active_seconds', 'waiting_seconds', 'total_mmk', 'breakdown', 'extras', 'fare_snapshot', 'status', 'max_speed_kph', 'start_locality', 'end_locality'])
            ->orderByDesc('ended_at')->orderByDesc('id')->paginate(100);

        return response()->json($trips);
    }

    public function tripPoints(Request $request, string $clientId): JsonResponse
    {
        $trip = $request->user()->trips()->where('client_id', $clientId)->firstOrFail();

        return response()->json(['points' => app(ActiveTripService::class)->savedRoute($trip)]);
    }

    public function config(Request $request): JsonResponse
    {
        if (! in_array($request->header('X-Fare-Model'), ['schedules-v4', 'operations-v5'], true)) {
            return response()->json(['message' => 'Update Kilo Taxi to use the new fare settings.'], 426);
        }

        return response()->json($this->driverConfig($request->user(), true, true, $request->header('X-Fare-Model') === 'operations-v5'));
    }

    public function driverConfig(Driver $driver, bool $areas = false, bool $schedules = false, bool $operations = false): array
    {
        $timeRules = FareTimeRule::where('enabled', true)->orderBy('id')
            ->get(['name', 'start_minute', 'end_minute', 'amount'])->toArray();
        abort_if(! $schedules && count($timeRules) > 0, 426, 'Update Kilo Taxi to use automatic time fares.');
        $settings = FleetSetting::findOrFail(1);
        $fares = FarePreset::orderByRaw('case when id = ? then 0 else 1 end', [$settings->default_fare_id])
            ->orderBy('name')->get();
        $fare = $fares->firstWhere('id', $settings->default_fare_id) ?? $fares->first();
        abort_unless($fare, 503, 'No fare preset is configured.');
        $charges = DB::table('extra_charge_presets')->where('enabled', true)->orderBy('label')
            ->get(['id', 'label', 'amount', 'icon', 'show_price']);
        $snapshot = $fare->only([
            'name', 'base_fare', 'per_km',
            'waiting_per_minute', 'waiting_free_minutes', 'rounding',
        ]);
        $authorizedCharges = $charges->map(fn ($charge) => [
            'label' => $charge->label, 'amount' => (int) $charge->amount,
        ])->all();

        if ($operations) {
            $snapshot['one_drop_mmk'] = (int) $fare->one_drop_mmk;
            $authorizedCharges[] = ['label' => 'OneDrop', 'amount' => (int) $fare->one_drop_mmk];
        }

        $authorizations = [];
        if ($areas) {
            foreach ($fares as $preset) {
                $rates = $preset->only([
                    'name', 'base_fare', 'per_km',
                    'waiting_per_minute', 'waiting_free_minutes', 'rounding', 'area',
                ]);
                if ($operations) {
                    $rates['one_drop_mmk'] = (int) $preset->one_drop_mmk;
                }
                if ($schedules) {
                    $rates['time_rules'] = $timeRules;
                }
                $authorizations[$preset->id] = Crypt::encryptString(json_encode([
                    'driver_id' => $driver->id, 'fare' => $rates,
                    'charges' => $operations
                        ? [...$charges->map(fn ($charge) => ['label' => $charge->label, 'amount' => (int) $charge->amount])->all(),
                            ['label' => 'OneDrop', 'amount' => (int) $preset->one_drop_mmk]]
                        : $authorizedCharges,
                    ...($operations ? ['charge_icons' => $charges->pluck('icon', 'label')->all()] : []),
                    'commission_mmk' => (int) $settings->commission_mmk,
                ], JSON_THROW_ON_ERROR));
            }
        }

        return [
            'driver' => [
                ...$driver->only(['id', 'name', 'phone', 'address', 'car_type', 'vehicle_model', 'registration']),
                'has_profile_photo' => $driver->has_profile_photo,
            ],
            'fares' => $schedules
                ? $fares->map(fn ($preset) => [...$preset->toArray(), 'rounding' => 50, 'time_rules' => $timeRules])
                : $fares,
            'extra_charges' => $charges,
            'default_fare_id' => $fare->id,
            'fare_authorization' => Crypt::encryptString(json_encode([
                'driver_id' => $driver->id, 'fare' => $snapshot, 'charges' => $authorizedCharges,
            ], JSON_THROW_ON_ERROR)),
            ...($areas ? ['fare_authorizations' => $authorizations] : []),
            'hotline' => $settings->hotline,
        ];
    }

    public function submitTrip(Request $request): JsonResponse
    {
        $usesWaitingMinutes = $request->input('fare_snapshot.waiting_per_minute') !== null;
        $usesWaitingBlocks = $request->input('fare_snapshot.waiting_block_minutes') !== null;
        $data = $request->validate([
            'status' => ['sometimes', 'string', 'in:completed,cancelled'],
            'client_id' => ['required', 'uuid'],
            'started_at' => ['required', 'date'],
            'ended_at' => ['required', 'date', 'after_or_equal:started_at'],
            'distance_m' => ['required', 'integer', 'min:0', 'max:1000000000'],
            'max_speed_kph' => ['sometimes', 'nullable', 'numeric', 'between:0,200'],
            'start_locality' => ['sometimes', 'nullable', 'string', 'max:160'],
            'end_locality' => ['sometimes', 'nullable', 'string', 'max:160'],
            'active_seconds' => ['required', 'integer', 'min:0', 'max:10000000'],
            'waiting_seconds' => ['required', 'integer', 'min:0', 'lte:active_seconds'],
            'total_mmk' => ['required', 'integer', 'min:0', 'max:100000000000'],
            'breakdown' => ['required', 'array:base_mmk,distance_mmk,waiting_mmk,extras_mmk,adjustment_mmk,time_mmk'],
            'breakdown.time_mmk' => ['sometimes', 'integer', 'min:0'],
            'breakdown.base_mmk' => ['required', 'integer', 'min:0'],
            'breakdown.distance_mmk' => ['required', 'integer', 'min:0'],
            'breakdown.waiting_mmk' => ['required', 'integer', 'min:0'],
            'breakdown.extras_mmk' => ['required', 'integer', 'min:0'],
            'breakdown.adjustment_mmk' => ['required', 'integer', 'min:0'],
            'extras' => ['present', 'array', 'max:1000'],
            'extras.*' => ['array:label,amount'],
            'extras.*.label' => ['required', 'string', 'max:100'],
            'extras.*.amount' => ['required', 'integer', 'min:0', 'max:10000000'],
            'fare_snapshot' => ['required', 'array:name,base_fare,included_meters,per_km,per_wait_minute,minimum_fare,waiting_kph,waiting_block_minutes,waiting_block_amount,waiting_per_minute,waiting_free_minutes,rounding,area,time_rules,one_drop_mmk'],
            'fare_snapshot.waiting_free_minutes' => ['sometimes', 'integer', 'min:0', 'max:1440'],
            'fare_snapshot.time_rules' => ['sometimes', 'array'],
            'fare_snapshot.time_rules.*' => ['array:name,start_minute,end_minute,amount'],
            'fare_snapshot.time_rules.*.name' => ['required', 'string', 'max:100'],
            'fare_snapshot.time_rules.*.start_minute' => ['required', 'integer', 'between:0,1439'],
            'fare_snapshot.time_rules.*.end_minute' => ['required', 'integer', 'between:0,1439'],
            'fare_snapshot.time_rules.*.amount' => ['required', 'integer', 'min:1'],
            'fare_snapshot.area' => ['sometimes', 'string', 'in:city,outside'],
            'fare_snapshot.name' => ['required', 'string', 'max:100'],
            'fare_snapshot.base_fare' => ['required', 'integer', 'min:0'],
            'fare_snapshot.per_km' => ['required', 'integer', 'min:0'],
            ...($usesWaitingMinutes ? [
                'fare_snapshot.waiting_per_minute' => ['required', 'integer', 'min:0'],
            ] : ($usesWaitingBlocks ? [
                'fare_snapshot.waiting_block_minutes' => ['required', 'integer', 'min:1'],
                'fare_snapshot.waiting_block_amount' => ['required', 'integer', 'min:0'],
            ] : [
                'fare_snapshot.per_wait_minute' => ['required', 'integer', 'min:0'],
                'fare_snapshot.minimum_fare' => ['present', 'nullable', 'integer', 'min:0'],
                'fare_snapshot.waiting_kph' => ['required', 'integer', 'min:0'],
            ])),
            'fare_snapshot.rounding' => ['required', 'integer', 'min:1'],
            'fare_authorization' => ['required', 'string', 'max:1000000'],
            'route_points' => ['sometimes', 'array', 'max:100000'],
            'route_points.*.lat' => ['required', 'numeric', 'between:-90,90'],
            'route_points.*.lng' => ['required', 'numeric', 'between:-180,180'],
            'route_points.*.accuracy' => ['required', 'numeric', 'min:0', 'max:10000'],
            'route_points.*.time' => ['required', 'date'],
            'route_points.*.break_before' => ['sometimes', 'boolean'],
        ]);

        $commission = $this->verifyFare($data, $request->user()->id);
        unset($data['fare_authorization']);
        $data['status'] ??= 'completed';
        $data['route_points'] ??= [];
        if ($data['status'] === 'cancelled') {
            $data['total_mmk'] = 0;
        }

        $data['started_at'] = CarbonImmutable::parse($data['started_at'])->utc()->format('Y-m-d H:i:s');
        $data['ended_at'] = CarbonImmutable::parse($data['ended_at'])->utc()->format('Y-m-d H:i:s');
        $driver = $request->user();

        return DB::transaction(function () use ($data, $driver, $commission) {
            $trip = $driver->trips()->withTrashed()->firstOrCreate(['client_id' => $data['client_id']], $data);

            if (! $trip->wasRecentlyCreated) {
                $existing = $trip->only([
                    'distance_m', 'active_seconds', 'waiting_seconds', 'total_mmk',
                    'breakdown', 'extras', 'fare_snapshot', 'route_points', 'status',
                ]);
                $existing['route_points'] ??= [];
                foreach (['max_speed_kph', 'start_locality', 'end_locality'] as $key) {
                    if (array_key_exists($key, $data)) {
                        $existing[$key] = $trip->{$key};
                    }
                }
                $incoming = array_intersect_key($data, $existing);
                $sameRoute = true;
                if ($trip->submitted_route_hash !== null) {
                    $sameRoute = $trip->submitted_route_hash === app(ActiveTripService::class)->submittedRouteHash($data['route_points']);
                    unset($existing['route_points'], $incoming['route_points']);
                }
                if (! $sameRoute || $existing != $incoming
                    || $trip->started_at->utc()->format('Y-m-d H:i:s') !== $data['started_at']
                    || $trip->ended_at->utc()->format('Y-m-d H:i:s') !== $data['ended_at']) {
                    return response()->json(['message' => 'This trip identifier already has different data.'], 409);
                }
            }

            if ($trip->wasRecentlyCreated && $trip->status === 'completed') {
                if ($commission > 0) {
                    DB::table('wallet_entries')->insert([
                        'driver_id' => $driver->id, 'wallet_id' => $driver->wallet()->firstOrFail()->id, 'trip_id' => $trip->id,
                        'amount' => -$commission, 'reason' => 'Trip commission',
                        'created_at' => now(), 'updated_at' => now(),
                    ]);
                }
            }

            return response()->json(['id' => $trip->id, 'client_id' => $trip->client_id]);
        });
    }

    private function verifyFare(array $data, int $driverId): int
    {
        try {
            $authorization = json_decode(Crypt::decryptString($data['fare_authorization']), true, flags: JSON_THROW_ON_ERROR);
        } catch (DecryptException|\JsonException) {
            throw ValidationException::withMessages(['fare_authorization' => 'Invalid fare authorization.']);
        }

        $fare = $authorization['fare'] ?? [];
        if (($authorization['driver_id'] ?? null) !== $driverId || $fare != $data['fare_snapshot']) {
            throw ValidationException::withMessages(['fare_authorization' => 'The fare does not match the authorized preset.']);
        }
        if (! array_key_exists('time_rules', $fare) && FareTimeRule::where('enabled', true)->exists()) {
            throw ValidationException::withMessages(['fare_authorization' => 'Update Kilo Taxi to use automatic time fares.']);
        }
        foreach ($data['extras'] as $extra) {
            if (! in_array($extra, $authorization['charges'] ?? [])) {
                throw ValidationException::withMessages(['extras' => 'An extra charge is not authorized.']);
            }
        }

        $base = (int) $fare['base_fare'];
        // Previously issued, signed authorizations can still be submitted.
        $distance = (int) round(max(0, $data['distance_m'] - ($fare['included_meters'] ?? 0)) * $fare['per_km'] / 1000);
        $usesWaitingBlocks = isset($fare['waiting_block_minutes'], $fare['waiting_block_amount']);
        $usesWaitingMinutes = isset($fare['waiting_per_minute']);
        $waiting = $usesWaitingMinutes
            ? max(0, intdiv((int) $data['waiting_seconds'], 60) - (int) ($fare['waiting_free_minutes'] ?? 0)) * (int) $fare['waiting_per_minute']
            : ($usesWaitingBlocks
                ? intdiv((int) $data['waiting_seconds'], (int) $fare['waiting_block_minutes'] * 60) * (int) $fare['waiting_block_amount']
                : (int) round($data['waiting_seconds'] * $fare['per_wait_minute'] / 60));
        $extras = array_sum(array_column($data['extras'], 'amount'));
        $time = 0;
        if (array_key_exists('time_rules', $fare)) {
            $start = CarbonImmutable::parse($data['started_at'])->timestamp;
            $end = CarbonImmutable::parse($data['ended_at'])->timestamp;
            foreach ($fare['time_rules'] as $rule) {
                if (FareTimeRule::applies($rule, $start, $end)) {
                    $time += $rule['amount'];
                }
            }
        }
        $subtotal = $base + $distance + $waiting + $extras + $time;
        $amount = ($usesWaitingMinutes || $usesWaitingBlocks) ? $subtotal : max($subtotal, $fare['minimum_fare'] ?? 0);
        $total = intdiv($amount + $fare['rounding'] - 1, $fare['rounding']) * $fare['rounding'];
        $expected = [
            'base_mmk' => $base, 'distance_mmk' => $distance, 'waiting_mmk' => $waiting,
            'extras_mmk' => $extras, 'adjustment_mmk' => $total - $subtotal,
        ];
        if (array_key_exists('time_rules', $fare)) {
            $expected['time_mmk'] = $time;
        }
        if ($expected != $data['breakdown'] || $total !== (int) $data['total_mmk']) {
            throw ValidationException::withMessages(['total_mmk' => 'The fare breakdown does not match the authorized rates.']);
        }

        return (int) ($authorization['commission_mmk'] ?? 0);
    }
}
