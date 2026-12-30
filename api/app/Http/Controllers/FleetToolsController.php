<?php

namespace App\Http\Controllers;

use App\Models\Driver;
use App\Models\FleetSetting;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class FleetToolsController extends Controller
{
    public function wallets(Request $request): JsonResponse
    {
        $driverId = $request->validate(['driver_id' => ['nullable', 'integer', 'exists:drivers,id']])['driver_id'] ?? null;
        $balances = Driver::query()->with('wallet')->orderBy('name')->get(['id', 'name', 'registration', 'profile_photo_path'])
            ->map(fn ($driver) => [
                ...$driver->only(['id', 'name', 'registration']),
                'has_profile_photo' => $driver->has_profile_photo,
                'wallet_id' => $driver->wallet?->id,
                'currency' => $driver->wallet?->currency ?? 'MMK',
                'balance' => (int) DB::table('wallet_entries')->where('driver_id', $driver->id)->sum('amount'),
            ]);

        return response()->json([
            'drivers' => $balances,
            'entries' => DB::table('wallet_entries')->when($driverId, fn ($query) => $query->where('driver_id', $driverId))
                ->orderByDesc('id')->limit(200)->get(),
        ]);
    }

    public function adjustWallet(Request $request): JsonResponse
    {
        $data = $request->validate([
            'driver_id' => ['required', 'integer', 'exists:drivers,id'],
            'reference' => ['required', 'uuid'],
            'amount' => ['required', 'integer', 'between:-100000000,100000000', 'not_in:0'],
            'reason' => ['required', 'string', 'max:255'],
        ]);
        $driver = Driver::findOrFail($data['driver_id']);
        $wallet = $driver->wallet()->firstOrFail();
        $entry = DB::transaction(function () use ($data, $wallet) {
            $existing = DB::table('wallet_entries')->where('reference', $data['reference'])->first();
            if ($existing) {
                abort_unless((int) $existing->driver_id === (int) $data['driver_id']
                    && (int) $existing->amount === (int) $data['amount']
                    && $existing->reason === $data['reason'], 409, 'Reference already used.');

                return $existing;
            }
            $id = DB::table('wallet_entries')->insertGetId([...$data, 'wallet_id' => $wallet->id, 'created_at' => now(), 'updated_at' => now()]);

            return DB::table('wallet_entries')->find($id);
        });

        return response()->json($entry, 201);
    }

    public function policy(): JsonResponse
    {
        return response()->json(FleetSetting::findOrFail(1)->only([
            'commission_mmk', 'minimum_version', 'android_store_url', 'ios_store_url', 'tile_template', 'tile_attribution', 'tile_attribution_url',
        ]));
    }

    public function updatePolicy(Request $request): JsonResponse
    {
        $data = $request->validate([
            'commission_mmk' => ['required', 'integer', 'between:0,10000000'],
            'minimum_version' => ['nullable', 'string', 'max:30', 'regex:/^\d+\.\d+\.\d+$/'],
            'android_store_url' => ['nullable', 'url:https', 'max:2000'],
            'ios_store_url' => ['nullable', 'url:https', 'max:2000'],
            'tile_template' => ['nullable', 'string', 'max:2000', function ($attribute, $value, $fail) {
                if (! str_starts_with($value, 'https://') || ! str_contains($value, '{z}')
                    || ! str_contains($value, '{x}') || ! str_contains($value, '{y}')) {
                    $fail('Use an HTTPS tile URL containing {z}, {x} and {y}.');
                }
            }],
            'tile_attribution' => ['required_with:tile_template', 'nullable', 'string', 'max:200'],
            'tile_attribution_url' => ['required_with:tile_template', 'nullable', 'url:https', 'max:2000'],
        ]);
        FleetSetting::findOrFail(1)->update($data);

        return $this->policy();
    }

    public function announcements(): JsonResponse
    {
        return response()->json(DB::table('fleet_announcements')->orderByDesc('id')->get());
    }

    public function saveAnnouncement(Request $request, ?int $announcement = null): JsonResponse
    {
        $data = $request->validate([
            'title' => ['required', 'string', 'max:150'],
            'message' => ['required', 'string', 'max:5000'],
            'published' => ['required', 'boolean'],
        ]);
        if ($announcement === null) {
            $announcement = DB::table('fleet_announcements')->insertGetId([...$data, 'created_at' => now(), 'updated_at' => now()]);
        } else {
            abort_unless(DB::table('fleet_announcements')->where('id', $announcement)->exists(), 404);
            DB::table('fleet_announcements')->where('id', $announcement)->update([...$data, 'updated_at' => now()]);
        }

        return response()->json(DB::table('fleet_announcements')->find($announcement));
    }

    public function deleteAnnouncement(int $announcement): JsonResponse
    {
        abort_unless(DB::table('fleet_announcements')->where('id', $announcement)->delete(), 404);

        return response()->json(['message' => 'Announcement deleted.']);
    }

    public function driverTools(Request $request): JsonResponse
    {
        $id = $request->user()->id;
        $notices = DB::table('fleet_announcements as a')
            ->leftJoin('announcement_reads as r', function ($join) use ($id) {
                $join->on('a.id', '=', 'r.announcement_id')->where('r.driver_id', '=', $id);
            })->where('a.published', true)->orderByDesc('a.id')
            ->get(['a.id', 'a.title', 'a.message', 'a.created_at', 'r.read_at']);
        $entries = DB::table('wallet_entries')->where('driver_id', $id)->orderByDesc('id')->limit(200)->get();
        $policy = FleetSetting::findOrFail(1)->only(['commission_mmk', 'minimum_version', 'android_store_url', 'ios_store_url', 'tile_template', 'tile_attribution', 'tile_attribution_url']);

        return response()->json([
            'announcements' => $notices,
            'wallet' => ['id' => $request->user()->wallet()->firstOrFail()->id, 'currency' => 'MMK',
                'balance' => (int) DB::table('wallet_entries')->where('driver_id', $id)->sum('amount'), 'entries' => $entries],
            'policy' => $policy,
        ]);
    }

    public function readAnnouncement(Request $request, int $announcement): JsonResponse
    {
        abort_unless(DB::table('fleet_announcements')->where('id', $announcement)->where('published', true)->exists(), 404);
        DB::table('announcement_reads')->insertOrIgnore([
            'announcement_id' => $announcement, 'driver_id' => $request->user()->id, 'read_at' => now(),
        ]);

        return response()->json(['message' => 'Announcement marked as read.']);
    }
}
