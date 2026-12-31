<?php

namespace App\Http\Controllers;

use App\Models\Driver;
use App\Models\FarePreset;
use App\Models\FleetSetting;
use App\Models\Trip;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class AdminFleetController extends Controller
{
    public function overview(Request $request): JsonResponse
    {
        $period = (int) ($request->validate(['period' => ['sometimes', 'integer', Rule::in([7, 30])]])['period'] ?? 7);
        $period = in_array($period, [7, 30], true) ? $period : 7;
        $today = CarbonImmutable::now('Asia/Yangon')->startOfDay();
        $start = $today->subDays($period - 1);
        $query = Trip::query()->where('status', 'completed')
            ->where('ended_at', '>=', $start->utc())
            ->where('ended_at', '<', $today->addDay()->utc());
        $totals = (clone $query)->selectRaw('COALESCE(SUM(total_mmk), 0) as revenue_mmk, COUNT(*) as trip_count, COUNT(DISTINCT driver_id) as active_drivers, COALESCE(SUM(distance_m), 0) as distance_m')->first();
        $days = (clone $query)
            ->selectRaw("date(ended_at, '+6 hours', '+30 minutes') as day, SUM(total_mmk) as total")
            ->groupBy('day')->get()->keyBy('day');
        $daily = [];
        for ($index = 0; $index < $period; $index++) {
            $date = $start->addDays($index)->toDateString();
            $daily[] = ['date' => $date, 'total_mmk' => (int) ($days->get($date)->total ?? 0)];
        }

        return response()->json([
            'totals' => [
                'revenue_mmk' => (int) $totals->revenue_mmk,
                'trip_count' => (int) $totals->trip_count,
                'active_drivers' => (int) $totals->active_drivers,
                'distance_m' => (int) $totals->distance_m,
                'driver_count' => Driver::count(),
            ],
            'daily' => $daily,
            'recent_trips' => (clone $query)->with('driver:id,name,registration,archived_registration,profile_photo_path')->latest('ended_at')->limit(6)->get(),
        ]);
    }

    public function drivers(Request $request): JsonResponse
    {
        $search = $request->validate(['search' => ['nullable', 'string', 'max:100']])['search'] ?? '';
        $drivers = Driver::query()
            ->when($search !== '', fn ($query) => $query->where(function ($query) use ($search) {
                $query->where('name', 'like', "%$search%")
                    ->orWhere('phone', 'like', "%$search%")
                    ->orWhere('registration', 'like', "%$search%");
            }))
            ->orderBy('name')->get();

        return response()->json($drivers);
    }

    public function createDriver(Request $request): JsonResponse
    {
        $data = $request->validate([...$this->driverRules(), 'profile_photo' => ['sometimes', ...DriverPhotoController::rules()]], [
            'registration.unique' => 'This vehicle registration is already assigned to another driver. Check the driver directory, including rejected registrations.',
        ]);
        unset($data['profile_photo']);
        $data['name'] = trim($data['name'] ?? '') ?: $data['phone'];
        $data['login_phone'] = Driver::normalizePhone($data['phone']);
        $this->validateLoginPhone($data['login_phone']);
        $data['password'] = Hash::make($data['password']);
        $data['enabled'] = true;

        $path = $request->hasFile('profile_photo')
            ? DriverPhotoController::store($request->file('profile_photo')) : null;
        try {
            if ($path) {
                $data['profile_photo_path'] = $path;
            }
            $driver = Driver::create($data);
        } catch (\Throwable $error) {
            if ($path) {
                Storage::disk('local')->delete($path);
            }
            throw $error;
        }

        return response()->json($driver->fresh(), 201);
    }

    public function driver(Driver $driver): JsonResponse
    {
        return response()->json($driver);
    }

    public function updateDriver(Request $request, Driver $driver): JsonResponse
    {
        $data = $request->validate([...$this->driverRules($driver, true), 'profile_photo' => ['sometimes', ...DriverPhotoController::rules()]], [
            'registration.unique' => 'This vehicle registration is already assigned to another driver. Check the driver directory, including rejected registrations.',
        ]);
        unset($data['profile_photo']);
        if ($data['enabled'] ?? false) {
            $data['registration_rejected_at'] = null;
            $data['registration_rejection_reason'] = null;
        }
        if (($data['enabled'] ?? false) && $driver->registration_pending) {
            $data['registration_pending'] = false;
        }
        if (array_key_exists('name', $data) && blank($data['name'])) {
            $data['name'] = $data['phone'] ?? $driver->phone ?? $driver->name;
        }
        if (array_key_exists('phone', $data)) {
            $data['login_phone'] = Driver::normalizePhone($data['phone']);
            $this->validateLoginPhone($data['login_phone'], $driver);
        }
        if (isset($data['password'])) {
            $data['password'] = Hash::make($data['password']);
        } else {
            unset($data['password']);
        }

        $oldPath = $driver->profile_photo_path;
        $path = $request->hasFile('profile_photo')
            ? DriverPhotoController::store($request->file('profile_photo')) : null;
        if ($path) {
            $data['profile_photo_path'] = $path;
        }
        try {
            DB::transaction(function () use ($driver, $data) {
                $revoke = array_key_exists('password', $data)
                    || (isset($data['login_phone']) && $data['login_phone'] !== $driver->login_phone);
                $driver->update($data);
                if (! $driver->enabled || $revoke) {
                    $driver->tokens()->delete();
                }
            });
        } catch (\Throwable $error) {
            if ($path) {
                Storage::disk('local')->delete($path);
            }
            throw $error;
        }
        if ($path && $oldPath) {
            Storage::disk('local')->delete($oldPath);
        }

        return response()->json($driver->fresh());
    }

    public function rejectDriver(Request $request, Driver $driver): JsonResponse
    {
        $data = $request->validate(['reason' => ['nullable', 'string', 'max:500']]);
        $updated = DB::transaction(function () use ($driver, $data) {
            $pending = Driver::whereKey($driver->id)->lockForUpdate()->firstOrFail();
            abort_unless($pending->registration_pending, 409, 'This registration is no longer pending.');
            $pending->update([
                'enabled' => false,
                'registration_pending' => false,
                'registration_rejected_at' => now(),
                'registration_rejection_reason' => $data['reason'] ?? null,
            ]);
            $pending->tokens()->delete();

            return $pending->fresh();
        });

        return response()->json($updated);
    }

    public function deleteDriver(Driver $driver): JsonResponse
    {
        $photo = DB::transaction(function () use ($driver) {
            $driver = Driver::whereKey($driver->id)->lockForUpdate()->firstOrFail();
            $snapshot = [
                'driver_name' => $driver->name,
                'driver_registration' => $driver->registration,
            ];
            DB::table('trips')->where('driver_id', $driver->id)->update($snapshot);
            DB::table('wallet_entries')->where('driver_id', $driver->id)->update($snapshot);
            DB::table('announcement_reads')->where('driver_id', $driver->id)->delete();
            $driver->tokens()->delete();
            $driver->wallet()->delete();
            $photo = $driver->profile_photo_path;
            $driver->forceDelete();

            return $photo;
        });
        if ($photo) {
            Storage::disk('local')->delete($photo);
        }

        return response()->json(['message' => 'Driver account permanently deleted. Trip and financial history are retained.']);
    }

    public function extraCharges(): JsonResponse
    {
        return response()->json(DB::table('extra_charge_presets')->orderBy('label')->get());
    }

    public function createExtraCharge(Request $request): JsonResponse
    {
        $data = $request->validate($this->extraChargeRules());
        $id = DB::table('extra_charge_presets')->insertGetId([
            ...$data, 'enabled' => $data['enabled'] ?? true, 'created_at' => now(), 'updated_at' => now(),
        ]);

        return response()->json(DB::table('extra_charge_presets')->find($id), 201);
    }

    public function updateExtraCharge(Request $request, int $charge): JsonResponse
    {
        abort_unless(DB::table('extra_charge_presets')->where('id', $charge)->exists(), 404);
        $data = $request->validate($this->extraChargeRules());
        DB::table('extra_charge_presets')->where('id', $charge)->update([...$data, 'updated_at' => now()]);

        return response()->json(DB::table('extra_charge_presets')->find($charge));
    }

    public function deleteExtraCharge(int $charge): JsonResponse
    {
        abort_unless(DB::table('extra_charge_presets')->where('id', $charge)->delete(), 404);

        return response()->json(['message' => 'Extra charge deleted.']);
    }

    public function trips(Request $request): JsonResponse
    {
        $data = $request->validate([
            ...$this->tripFilters($request),
            'page' => ['sometimes', 'integer', 'min:1'],
        ]);
        $throughId = (int) Trip::withTrashed()->max('id');
        $trips = $this->matchingTrips($data)->where('id', '<=', $throughId)
            ->with('driver:id,name,registration,archived_registration,profile_photo_path')
            ->latest('ended_at')->orderByDesc('id')->paginate(20);

        return response()->json([...$trips->toArray(), 'through_id' => $throughId]);
    }

    public function deleteTrip(Trip $trip): JsonResponse
    {
        return response()->json(['deleted' => Trip::query()->whereKey($trip->id)->delete()]);
    }

    public function deleteTrips(Request $request): JsonResponse
    {
        $data = $request->validate([
            ...$this->tripFilters($request),
            'mode' => ['required', Rule::in(['selected', 'filtered'])],
            'ids' => ['required_if:mode,selected', 'prohibited_if:mode,filtered', 'array', 'min:1'],
            'ids.*' => ['integer', 'min:1', 'distinct'],
            'expected_count' => ['required_if:mode,filtered', 'prohibited_if:mode,selected', 'integer', 'min:1'],
            'through_id' => ['required_if:mode,filtered', 'prohibited_if:mode,selected', 'integer', 'min:1'],
        ]);

        if ($data['mode'] === 'selected') {
            return response()->json(['deleted' => Trip::query()->whereIntegerInRaw('id', $data['ids'])->delete()]);
        }

        abort_unless(filled($data['search'] ?? null) || isset($data['status']) || isset($data['from']) || isset($data['to']),
            422, 'Set a search, status, or date filter before deleting all matches.');

        $deleted = DB::transaction(function () use ($data) {
            $deleted = $this->matchingTrips($data)->where('id', '<=', $data['through_id'])->delete();
            abort_unless($deleted === (int) $data['expected_count'], 409, 'The matching trips changed. Select the trips again.');

            return $deleted;
        });

        return response()->json(['deleted' => $deleted]);
    }

    private function tripFilters(Request $request): array
    {
        return [
            'search' => ['nullable', 'string', 'max:100'],
            'status' => ['nullable', Rule::in(['completed', 'cancelled'])],
            'from' => ['nullable', 'date_format:Y-m-d'],
            'to' => ['nullable', 'date_format:Y-m-d', ...($request->filled('from') ? ['after_or_equal:from'] : [])],
        ];
    }

    private function matchingTrips(array $data): Builder
    {
        $search = $data['search'] ?? '';

        return Trip::query()
            ->when($data['status'] ?? null, fn ($query, $status) => $query->where('status', $status))
            ->when($data['from'] ?? null, fn ($query, $date) => $query->where('ended_at', '>=', CarbonImmutable::parse($date, 'Asia/Yangon')->utc()))
            ->when($data['to'] ?? null, fn ($query, $date) => $query->where('ended_at', '<', CarbonImmutable::parse($date, 'Asia/Yangon')->addDay()->utc()))
            ->when($search !== '', fn ($query) => $query->where(function ($query) use ($search) {
                $query->whereHas('driver', function ($query) use ($search) {
                    $query->where('name', 'like', "%$search%")->orWhere('registration', 'like', "%$search%");
                })->orWhere('driver_name', 'like', "%$search%")
                    ->orWhere('driver_registration', 'like', "%$search%");
            }));
    }

    public function trip(Trip $trip): JsonResponse
    {
        return response()->json($trip->load('driver:id,name,registration,archived_registration,profile_photo_path')->makeVisible('route_points'));
    }

    public function fares(): JsonResponse
    {
        return response()->json(FarePreset::orderBy('name')->get());
    }

    public function createFare(Request $request): JsonResponse
    {
        $data = $request->validate($this->fareRules());

        return response()->json(FarePreset::create([
            ...$data, 'per_wait_minute' => 0, 'minimum_fare' => null, 'waiting_kph' => 5, 'rounding' => 50,
        ]), 201);
    }

    public function updateFare(Request $request, FarePreset $fare): JsonResponse
    {
        $fare->update([...$request->validate($this->fareRules()), 'minimum_fare' => null, 'rounding' => 50]);

        return response()->json($fare->fresh());
    }

    public function deleteFare(Request $request, FarePreset $fare): JsonResponse
    {
        DB::transaction(function () use ($request, $fare) {
            $settings = FleetSetting::lockForUpdate()->findOrFail(1);
            abort_if(FarePreset::count() <= 1, 422, 'Keep at least one fare preset.');
            if ((int) $settings->default_fare_id === $fare->id) {
                $data = $request->validate([
                    'default_fare_id' => ['required', 'integer', 'exists:fare_presets,id', Rule::notIn([$fare->id])],
                ]);
                $settings->update(['default_fare_id' => $data['default_fare_id']]);
            }
            $fare->delete();
        });

        return response()->json(['message' => 'Fare preset deleted.']);
    }

    public function settings(): JsonResponse
    {
        return response()->json(FleetSetting::findOrFail(1));
    }

    public function updateSettings(Request $request): JsonResponse
    {
        $data = $request->validate([
            'hotline' => ['present', 'nullable', 'string', 'max:40', 'regex:/^[+0-9 ()-]+$/'],
            'default_fare_id' => ['required', 'integer', 'exists:fare_presets,id'],
        ]);
        $settings = FleetSetting::findOrFail(1);
        $settings->update($data);

        return response()->json($settings->fresh());
    }

    private function driverRules(?Driver $driver = null, bool $partial = false): array
    {
        $required = $partial ? ['sometimes', 'required'] : ['required'];

        return [
            'name' => ['sometimes', 'nullable', 'string', 'max:255'],
            'phone' => [...$required, 'string', 'max:40', 'regex:/^[+0-9 ()-]+$/'],
            'password' => $partial ? ['sometimes', 'nullable', 'string', 'min:8', 'max:128'] : ['required', 'string', 'min:8', 'max:128'],
            'address' => [...$required, 'string', 'max:255'],
            'car_type' => [...$required, Rule::in(['EV', 'Gas', 'Oil'])],
            'vehicle_model' => [...$required, 'string', 'max:255'],
            'registration' => [...$required, 'string', 'max:40', Rule::unique('drivers')->ignore($driver?->id)],
            'enabled' => ['sometimes', 'boolean'],
        ];
    }

    private function validateLoginPhone(string $phone, ?Driver $driver = null): void
    {
        validator(['phone' => $phone], [
            'phone' => ['required', 'digits_between:7,15', Rule::unique('drivers', 'login_phone')->ignore($driver?->id)],
        ])->validate();
    }

    private function extraChargeRules(): array
    {
        return [
            'label' => ['required', 'string', 'max:100', 'not_in:OneDrop'],
            'amount' => ['required', 'integer', 'min:1', 'max:10000000'],
            'enabled' => ['sometimes', 'boolean'],
            'show_price' => ['sometimes', 'boolean'],
            'icon' => ['sometimes', Rule::in(['plus', 'passenger', 'luggage', 'airport', 'pet', 'highway', 'bridge', 'night', 'demand'])],
        ];
    }

    private function fareRules(): array
    {
        return [
            'name' => ['required', 'string', 'max:100'],
            'area' => ['sometimes', Rule::in(['city', 'outside'])],
            'one_drop_mmk' => ['sometimes', 'integer', 'min:0', 'max:10000000'],
            'base_fare' => ['required', 'integer', 'min:0', 'max:10000000'],
            'per_km' => ['required', 'integer', 'min:0', 'max:1000000'],
            'waiting_per_minute' => ['required', 'integer', 'min:0', 'max:1000000'],
            'waiting_free_minutes' => ['required', 'integer', 'min:0', 'max:1440'],
        ];
    }
}
