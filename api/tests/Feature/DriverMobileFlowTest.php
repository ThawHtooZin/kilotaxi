<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class DriverMobileFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_phone_and_password_are_enough_to_create_a_driver(): void
    {
        $admin = User::factory()->admin()->create();
        $headers = ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
        $driver = $this->postJson('/api/v1/admin/drivers', [
            'phone' => '09111111111', 'password' => 'driver-password',
        ], $headers)->assertCreated()->assertJsonPath('has_password', true)->json();
        $this->assertNull($driver['vehicle_model']);
        $this->assertNull($driver['registration']);

        $this->app['auth']->forgetGuards();
        $this->postJson('/api/v1/driver/login', [
            'phone' => '+959111111111', 'password' => 'driver-password',
        ])->assertOk()->assertJsonPath('driver.id', $driver['id']);
    }

    public function test_admin_manages_a_driver_and_the_driver_signs_in(): void
    {
        $admin = User::factory()->admin()->create();
        $adminToken = $admin->createToken('admin', ['admin'])->plainTextToken;
        $headers = ['Authorization' => 'Bearer '.$adminToken];

        $driver = $this->postJson('/api/v1/admin/drivers', [
            'name' => 'Test Driver',
            'phone' => '09 123 456 789',
            'password' => 'driver-password',
            'vehicle_model' => 'Toyota',
            'registration' => 'YGN-1234',
        ], $headers)->assertCreated()->assertJsonMissingPath('password')->json();

        $this->postJson('/api/v1/driver/login', [
            'phone' => '+95 9 123 456 789',
            'password' => 'incorrect',
        ])->assertUnauthorized();

        $login = $this->postJson('/api/v1/driver/login', [
            'phone' => '+95 9 123 456 789',
            'password' => 'driver-password',
        ])->assertOk()->assertJsonPath('driver.id', $driver['id'])->json();
        $driverHeaders = ['Authorization' => 'Bearer '.$login['token']];

        $this->postJson('/api/v1/admin/extra-charges', [
            'label' => '+1 passenger', 'amount' => 500, 'enabled' => true,
        ], $headers)->assertCreated();
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/driver/config', $driverHeaders)
            ->assertOk()->assertJsonPath('extra_charges.0.amount', 500);

        $this->app['auth']->forgetGuards();
        $this->patchJson('/api/v1/admin/drivers/'.$driver['id'], ['enabled' => false], $headers)->assertOk();
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/driver/config', $driverHeaders)->assertUnauthorized();
        $this->postJson('/api/v1/driver/login', [
            'phone' => '09 123 456 789', 'password' => 'driver-password',
        ])->assertUnauthorized();

        $this->app['auth']->forgetGuards();
        $this->deleteJson('/api/v1/admin/drivers/'.$driver['id'], [], $headers)->assertOk();
        $this->assertSoftDeleted('drivers', ['id' => $driver['id']]);
    }

    public function test_a_trip_with_a_route_is_stored_once(): void
    {
        $admin = User::factory()->admin()->create();
        $adminHeaders = ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
        $driver = $this->postJson('/api/v1/admin/drivers', [
            'name' => 'Test Driver', 'phone' => '09123456789', 'password' => 'driver-password',
            'vehicle_model' => 'Toyota', 'registration' => 'YGN-1234',
        ], $adminHeaders)->assertCreated()->json();
        $this->postJson('/api/v1/admin/extra-charges', [
            'label' => '+1 passenger', 'amount' => 500, 'enabled' => true,
        ], $adminHeaders)->assertCreated();
        $login = $this->postJson('/api/v1/driver/login', [
            'phone' => '09123456789', 'password' => 'driver-password',
        ])->assertOk()->json();
        $headers = ['Authorization' => 'Bearer '.$login['token']];

        $trip = [
            'client_id' => (string) Str::uuid(),
            'started_at' => '2026-12-20T01:00:00Z',
            'ended_at' => '2026-12-20T01:10:00Z',
            'distance_m' => 3000, 'active_seconds' => 600, 'waiting_seconds' => 120,
            'total_mmk' => 3600,
            'fare_authorization' => $login['fare_authorization'],
            'breakdown' => ['base_mmk' => 1500, 'distance_mmk' => 1400, 'waiting_mmk' => 200, 'extras_mmk' => 500, 'adjustment_mmk' => 0],
            'extras' => [['label' => '+1 passenger', 'amount' => 500]],
            'fare_snapshot' => ['name' => 'Default', 'base_fare' => 1500, 'included_meters' => 1000,
                'per_km' => 700, 'per_wait_minute' => 100, 'minimum_fare' => 2000, 'waiting_kph' => 5, 'rounding' => 100],
            'route_points' => [
                ['lat' => 16.8, 'lng' => 96.15, 'accuracy' => 8, 'time' => '2026-12-20T01:02:00Z', 'break_before' => false],
                ['lat' => 16.81, 'lng' => 96.16, 'accuracy' => 8, 'time' => '2026-12-20T01:10:00Z', 'break_before' => false],
            ],
        ];

        $this->app['auth']->forgetGuards();
        $id = $this->postJson('/api/v1/driver/trips', $trip, $headers)->assertOk()->json('id');
        $this->postJson('/api/v1/driver/trips', $trip, $headers)->assertOk()->assertJsonPath('id', $id);
        $forged = $trip;
        $forged['fare_snapshot']['base_fare'] = 1;
        $this->postJson('/api/v1/driver/trips', $forged, $headers)->assertUnprocessable();
        $this->assertDatabaseCount('trips', 1);
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/admin/trips/'.$id, $adminHeaders)
            ->assertOk()->assertJsonPath('driver.id', $driver['id'])->assertJsonCount(2, 'route_points');

        $this->deleteJson('/api/v1/admin/drivers/'.$driver['id'], [], $adminHeaders)->assertOk();
        $this->getJson('/api/v1/admin/trips/'.$id, $adminHeaders)
            ->assertOk()->assertJsonPath('driver.name', 'Test Driver');
    }
}
