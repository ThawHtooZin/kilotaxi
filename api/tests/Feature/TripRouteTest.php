<?php

namespace Tests\Feature;

use App\Models\ActiveTrip;
use App\Models\Driver;
use App\Models\Trip;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class TripRouteTest extends TestCase
{
    use RefreshDatabase;

    private function trip(): Trip
    {
        $driver = Driver::create(['name' => 'Driver', 'enabled' => true]);

        return $driver->trips()->create([
            'client_id' => (string) Str::uuid(),
            'started_at' => '2026-12-20 01:00:00',
            'ended_at' => '2026-12-20 01:10:00',
            'distance_m' => 1000,
            'active_seconds' => 600,
            'waiting_seconds' => 0,
            'total_mmk' => 2000,
            'breakdown' => [],
            'extras' => [],
            'fare_snapshot' => [],
            'route_points' => [
                ['lat' => 16.8, 'lng' => 96.15, 'accuracy' => 8, 'time' => '2026-12-20T01:00:00Z'],
                ['lat' => 16.81, 'lng' => 96.16, 'accuracy' => 8, 'time' => '2026-12-20T01:00:10Z'],
                ['lat' => 16.82, 'lng' => 96.17, 'accuracy' => 8, 'time' => '2026-12-20T01:02:00Z'],
            ],
        ]);
    }

    private function adminHeaders(): array
    {
        $admin = User::factory()->admin()->create();

        return ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
    }

    public function test_route_is_protected_and_preserves_gps_gaps_without_a_matcher(): void
    {
        config(['services.osrm.url' => null]);
        Http::fake();
        $trip = $this->trip();
        $path = '/api/v1/admin/trips/'.$trip->id.'/route';

        $this->getJson($path)->assertUnauthorized();
        $this->getJson($path, $this->adminHeaders())
            ->assertOk()->assertJsonPath('mode', 'gps')
            ->assertJsonPath('reason', 'matching_not_configured')
            ->assertJsonCount(2, 'segments')
            ->assertJsonCount(2, 'gps_samples')
            ->assertJsonPath('gps_samples.0.0.accuracy', 8)
            ->assertJsonPath('gps_samples.0.0.timestamp', strtotime('2026-12-20T01:00:00Z'));
        Http::assertNothingSent();
    }

    public function test_route_uses_the_configured_matcher_and_falls_back_on_failure(): void
    {
        config(['services.osrm.url' => 'http://osrm.internal']);
        $failed = false;
        Http::fake(function () use (&$failed) {
            return $failed ? Http::response(['code' => 'NoMatch'], 400) : Http::response([
                'code' => 'Ok',
                'matchings' => [[
                    'confidence' => 0.9,
                    'geometry' => ['coordinates' => [[96.15, 16.8], [96.16, 16.81]]],
                ]],
            ]);
        });
        $trip = $this->trip();
        $trip->update(['route_points' => array_slice($trip->route_points, 0, 2)]);
        $headers = $this->adminHeaders();
        $path = '/api/v1/admin/trips/'.$trip->id.'/route';

        $this->getJson($path, $headers)->assertOk()->assertJsonPath('mode', 'road')
            ->assertJsonPath('segments.0.0.0', 16.8)
            ->assertJsonPath('segments.0.0.1', 96.15)
            ->assertJsonPath('gps_samples.0.1.lng', 96.16);
        Http::assertSent(fn ($request): bool => str_contains($request->url(), '/match/v1/driving/'));

        $failed = true;
        $this->getJson($path, $headers)->assertOk()->assertJsonPath('mode', 'gps')
            ->assertJsonPath('reason', 'matching_unavailable');
    }

    public function test_a_previously_completed_trip_can_still_read_separately_stored_samples(): void
    {
        config(['services.osrm.url' => null]);
        $trip = $this->trip();
        $active = ActiveTrip::factory()->create([
            'driver_id' => $trip->driver_id, 'client_id' => $trip->client_id, 'trip_id' => $trip->id, 'status' => 'ended',
        ]);
        $sample = $active->samples()->create([
            'sequence' => 1, 'latitude' => 16.805, 'longitude' => 96.155,
            'recorded_at' => '2026-12-20 01:00:05',
        ]);

        $this->getJson('/api/v1/admin/trips/'.$trip->id.'/route', $this->adminHeaders())
            ->assertOk()->assertJsonPath('gps_samples.0.1.lat', 16.805);
        $this->assertModelExists($sample);
    }
}
