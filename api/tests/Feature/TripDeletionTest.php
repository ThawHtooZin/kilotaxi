<?php

namespace Tests\Feature;

use App\Models\ActiveTrip;
use App\Models\Driver;
use App\Models\Trip;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class TripDeletionTest extends TestCase
{
    use RefreshDatabase;

    public function test_only_admins_can_delete_and_wallet_history_is_preserved(): void
    {
        $trip = Trip::factory()->create();
        DB::table('wallet_entries')->insert([
            'driver_id' => $trip->driver_id, 'trip_id' => $trip->id, 'amount' => -500, 'reason' => 'Trip commission',
        ]);
        $active = ActiveTrip::factory()->for($trip->driver)->create([
            'trip_id' => $trip->id, 'client_id' => $trip->client_id, 'status' => 'ended',
        ]);
        $url = '/api/v1/admin/trips/'.$trip->id;
        $driverHeaders = ['Authorization' => 'Bearer '.$trip->driver->createToken('driver', ['driver'])->plainTextToken];

        $this->deleteJson($url)->assertUnauthorized();
        $this->deleteJson($url, [], $driverHeaders)->assertForbidden();
        $this->app['auth']->forgetGuards();
        $this->withHeaders($this->adminHeaders());
        $this->deleteJson($url)->assertOk()->assertJsonPath('deleted', 1);
        $this->getJson($url)->assertNotFound();
        $this->getJson($url.'/route')->assertNotFound();
        $this->getJson('/api/v1/admin/live-trips/'.$active->id.'/route')->assertNotFound();

        $this->assertSoftDeleted($trip);
        $this->assertDatabaseHas('wallet_entries', ['trip_id' => $trip->id, 'amount' => -500]);
        $this->app['auth']->forgetGuards();
        $this->withHeaders($driverHeaders)->getJson('/api/v1/driver/trips')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/driver/active-trips/'.$trip->client_id.'/samples')->assertNotFound();
    }

    public function test_selected_and_filtered_deletions_are_scoped_to_the_confirmed_trips(): void
    {
        $this->withHeaders($this->adminHeaders());
        $driver = Driver::factory()->create(['name' => 'Fleet Sample']);
        $onDate = ['ended_at' => '2026-12-31 17:29:59', 'status' => 'completed'];
        $matches = Trip::factory()->count(21)->for($driver)->create($onDate);
        $nextDay = Trip::factory()->for($driver)->create([...$onDate, 'ended_at' => '2026-12-31 17:30:00']);
        $cancelled = Trip::factory()->for($driver)->create([...$onDate, 'status' => 'cancelled']);
        $other = Trip::factory()->create($onDate);
        $list = '/api/v1/admin/trips';
        $url = $list.'/bulk-delete';
        $filters = ['search' => 'Fleet Sample', 'status' => 'completed', 'from' => '2026-12-31', 'to' => '2026-12-31'];

        $page = $this->getJson($list.'?'.http_build_query($filters))->assertOk()
            ->assertJsonPath('total', 21)->assertJsonCount(20, 'data');
        $confirmed = ['mode' => 'filtered', 'expected_count' => 21, 'through_id' => $page->json('through_id')];
        $this->postJson($url, $confirmed)->assertUnprocessable();
        $this->postJson($url, [...$confirmed, ...$filters, 'expected_count' => 20])->assertConflict();
        $this->assertNotSoftDeleted($matches->first());

        $new = Trip::factory()->for($driver)->create($onDate);
        $this->postJson($url, [...$confirmed, ...$filters])->assertOk()->assertJsonPath('deleted', 21);
        $this->getJson($list.'?'.http_build_query($filters))->assertOk()->assertJsonPath('total', 1);
        $this->postJson($url, ['mode' => 'selected', 'ids' => [$other->id, $new->id]])
            ->assertOk()->assertJsonPath('deleted', 2);
        $this->assertSoftDeleted($other);
        $this->assertSoftDeleted($new);
        $this->assertNotSoftDeleted($nextDay);
        $this->assertNotSoftDeleted($cancelled);
    }

    public function test_a_driver_retry_does_not_restore_a_deleted_trip(): void
    {
        $trip = Trip::factory()->create();
        $fare = $trip->fare_snapshot;
        $payload = [
            ...$trip->only(['client_id', 'distance_m', 'active_seconds', 'waiting_seconds',
                'total_mmk', 'breakdown', 'extras', 'fare_snapshot']),
            'started_at' => $trip->started_at->toISOString(),
            'ended_at' => $trip->ended_at->toISOString(),
            'fare_authorization' => Crypt::encryptString(json_encode(['driver_id' => $trip->driver_id, 'fare' => $fare, 'charges' => []], JSON_THROW_ON_ERROR)),
        ];

        $this->deleteJson('/api/v1/admin/trips/'.$trip->id, [], $this->adminHeaders())->assertOk();
        $this->app['auth']->forgetGuards();
        $driverHeaders = ['Authorization' => 'Bearer '.$trip->driver->createToken('driver', ['driver'])->plainTextToken];
        $this->postJson('/api/v1/driver/trips', $payload, $driverHeaders)->assertOk()->assertJsonPath('id', $trip->id);
        $this->assertSoftDeleted($trip);
        $this->assertDatabaseCount('trips', 1);
    }

    private function adminHeaders(): array
    {
        $admin = User::factory()->admin()->create();

        return ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
    }
}
