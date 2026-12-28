<?php

namespace Tests\Feature;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Str;
use Tests\TestCase;

class DriverMobileFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_each_driver_has_a_wallet_and_history_is_scoped_to_the_driver(): void
    {
        $driver = Driver::factory()->create();
        $other = Driver::factory()->create();
        $this->assertDatabaseHas('driver_wallets', ['driver_id' => $driver->id, 'currency' => 'MMK']);
        $this->assertDatabaseHas('driver_wallets', ['driver_id' => $other->id, 'currency' => 'MMK']);

        $tripData = [
            'started_at' => now()->subMinutes(10), 'ended_at' => now(),
            'distance_m' => 1000, 'active_seconds' => 600, 'waiting_seconds' => 0,
            'total_mmk' => 1500, 'breakdown' => [], 'extras' => [],
            'fare_snapshot' => [], 'route_points' => [], 'status' => 'completed',
        ];
        $ownTrip = $driver->trips()->create([...$tripData, 'client_id' => (string) Str::uuid()]);
        $otherTrip = $other->trips()->create([...$tripData, 'client_id' => (string) Str::uuid()]);
        $headers = ['Authorization' => 'Bearer '.$driver->createToken('driver', ['driver'])->plainTextToken];

        $this->getJson('/api/v1/driver/trips', $headers)
            ->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.client_id', $ownTrip->client_id);
        $this->getJson('/api/v1/driver/trips/'.$otherTrip->client_id.'/points', $headers)->assertNotFound();
        $this->getJson('/api/v1/driver/tools', $headers)
            ->assertOk()->assertJsonPath('wallet.id', $driver->wallet->id)->assertJsonPath('wallet.balance', 0);
    }

    protected function setUp(): void
    {
        parent::setUp();

        $this->withHeader('X-Fare-Model', 'blocks-v1');
    }

    public function test_updated_fare_rates_are_returned_to_the_driver(): void
    {
        $admin = User::factory()->admin()->create();
        $adminHeaders = ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
        $this->postJson('/api/v1/admin/drivers', [
            'phone' => '09123456789',
            'password' => 'driver-password',
        ], $adminHeaders)->assertCreated();
        $login = $this->postJson('/api/v1/driver/login', [
            'phone' => '09123456789',
            'password' => 'driver-password',
        ])->assertOk()->json();
        $driverHeaders = ['Authorization' => 'Bearer '.$login['token']];
        $fareId = $login['default_fare_id'];

        $this->app['auth']->forgetGuards();
        $this->patchJson('/api/v1/admin/fares/'.$fareId, [
            'name' => 'Updated', 'base_fare' => 1800, 'included_meters' => 500,
            'per_km' => 900, 'waiting_block_minutes' => 3, 'waiting_block_amount' => 600,
            'rounding' => 1,
        ], $adminHeaders)->assertOk();
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/driver/config', $driverHeaders)
            ->assertOk()->assertJsonPath('fares.0.base_fare', 1800)
            ->assertJsonPath('fares.0.per_km', 900)
            ->assertJsonPath('fares.0.waiting_block_minutes', 3)
            ->assertJsonPath('fares.0.waiting_block_amount', 600)
            ->assertJsonPath('fares.0.minimum_fare', null);
    }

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
        ])->assertForbidden();

        $this->app['auth']->forgetGuards();
        $this->deleteJson('/api/v1/admin/drivers/'.$driver['id'], [], $headers)->assertOk();
        $this->assertDatabaseMissing('drivers', ['id' => $driver['id']]);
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
            'max_speed_kph' => 53.4, 'start_locality' => 'Yangon, Myanmar',
            'end_locality' => 'Yangon, Myanmar',
            'total_mmk' => 4100,
            'fare_authorization' => $login['fare_authorization'],
            'breakdown' => ['base_mmk' => 1500, 'distance_mmk' => 2100, 'waiting_mmk' => 0, 'extras_mmk' => 500, 'adjustment_mmk' => 0],
            'extras' => [['label' => '+1 passenger', 'amount' => 500]],
            'fare_snapshot' => ['name' => 'Default', 'base_fare' => 1500, 'included_meters' => 0,
                'per_km' => 700, 'waiting_block_minutes' => 5, 'waiting_block_amount' => 1000, 'rounding' => 1],
            'route_points' => [
                ['lat' => 16.8, 'lng' => 96.15, 'accuracy' => 8, 'time' => '2026-12-20T01:02:00Z', 'break_before' => false],
                ['lat' => 16.81, 'lng' => 96.16, 'accuracy' => 8, 'time' => '2026-12-20T01:10:00Z', 'break_before' => false],
            ],
        ];

        $this->app['auth']->forgetGuards();
        $id = $this->postJson('/api/v1/driver/trips', $trip, $headers)->assertOk()->json('id');
        $this->postJson('/api/v1/driver/trips', $trip, $headers)->assertOk()->assertJsonPath('id', $id);
        $changed = $trip;
        $changed['max_speed_kph'] = 60;
        $this->postJson('/api/v1/driver/trips', $changed, $headers)->assertConflict();
        $this->getJson('/api/v1/driver/trips', $headers)->assertOk()
            ->assertJsonPath('data.0.max_speed_kph', 53.4)
            ->assertJsonPath('data.0.start_locality', 'Yangon, Myanmar')
            ->assertJsonPath('data.0.end_locality', 'Yangon, Myanmar');
        $forged = $trip;
        $forged['fare_snapshot']['base_fare'] = 1;
        $this->postJson('/api/v1/driver/trips', $forged, $headers)->assertUnprocessable();
        $this->assertDatabaseCount('trips', 1);
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/admin/trips/'.$id, $adminHeaders)
            ->assertOk()->assertJsonPath('driver.id', $driver['id'])->assertJsonCount(2, 'route_points');

        $this->deleteJson('/api/v1/admin/drivers/'.$driver['id'], [], $adminHeaders)->assertOk();
        $this->getJson('/api/v1/admin/trips/'.$id, $adminHeaders)
            ->assertOk()->assertJsonPath('driver', null)->assertJsonPath('driver_name', 'Test Driver');
    }

    public function test_distance_and_completed_waiting_blocks_are_verified(): void
    {
        [$headers, $config] = $this->driverSession();
        $fare = [
            'name' => 'Default', 'base_fare' => 1500, 'included_meters' => 0, 'per_km' => 700,
            'waiting_block_minutes' => 5, 'waiting_block_amount' => 1000, 'rounding' => 1,
        ];

        foreach ([[200, 0, 1640], [2000, 0, 2900], [200, 299, 1640], [200, 300, 2640], [200, 599, 2640], [200, 600, 3640]] as [$meters, $seconds, $total]) {
            $waiting = intdiv($seconds, 300) * 1000;
            $trip = [
                'client_id' => (string) Str::uuid(),
                'started_at' => '2026-12-20T01:00:00Z', 'ended_at' => '2026-12-20T02:00:00Z',
                'distance_m' => $meters, 'active_seconds' => 3600, 'waiting_seconds' => $seconds,
                'total_mmk' => $total, 'fare_authorization' => $config['fare_authorization'],
                'breakdown' => [
                    'base_mmk' => 1500, 'distance_mmk' => (int) round($meters * 700 / 1000),
                    'waiting_mmk' => $waiting, 'extras_mmk' => 0, 'adjustment_mmk' => 0,
                ],
                'extras' => [], 'fare_snapshot' => $fare,
            ];
            $this->postJson('/api/v1/driver/trips', $trip, $headers)->assertOk();
        }

        $trip['client_id'] = (string) Str::uuid();
        $trip['breakdown']['waiting_mmk'] = 2001;
        $trip['total_mmk']++;
        $this->postJson('/api/v1/driver/trips', $trip, $headers)->assertUnprocessable();
    }

    public function test_an_older_authorized_trip_can_still_sync(): void
    {
        $driver = Driver::factory()->create();
        $headers = ['Authorization' => 'Bearer '.$driver->createToken('driver', ['driver'])->plainTextToken];
        $fare = [
            'name' => 'Default', 'base_fare' => 1500, 'included_meters' => 1000, 'per_km' => 700,
            'per_wait_minute' => 100, 'minimum_fare' => 2000, 'waiting_kph' => 5, 'rounding' => 100,
        ];
        $authorization = Crypt::encryptString(json_encode([
            'driver_id' => $driver->id, 'fare' => $fare, 'charges' => [],
        ], JSON_THROW_ON_ERROR));
        $this->postJson('/api/v1/driver/trips', [
            'client_id' => (string) Str::uuid(),
            'started_at' => '2026-12-20T01:00:00Z', 'ended_at' => '2026-12-20T01:03:00Z',
            'distance_m' => 200, 'active_seconds' => 180, 'waiting_seconds' => 0,
            'total_mmk' => 2000, 'fare_authorization' => $authorization,
            'breakdown' => ['base_mmk' => 1500, 'distance_mmk' => 0, 'waiting_mmk' => 0, 'extras_mmk' => 0, 'adjustment_mmk' => 500],
            'extras' => [], 'fare_snapshot' => $fare,
        ], $headers)->assertOk();
    }

    public function test_old_mobile_clients_are_asked_to_update(): void
    {
        $this->withHeader('X-Fare-Model', 'legacy')
            ->postJson('/api/v1/driver/login', ['phone' => '09123456789', 'password' => 'password'])
            ->assertStatus(426);
    }

    private function driverSession(): array
    {
        $driver = Driver::factory()->create();
        $headers = ['Authorization' => 'Bearer '.$driver->createToken('driver', ['driver'])->plainTextToken];
        $config = $this->getJson('/api/v1/driver/config', $headers)->assertOk()->json();

        return [$headers, $config];
    }
}
