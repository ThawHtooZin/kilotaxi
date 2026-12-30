<?php

namespace Tests\Feature;

use App\Models\Driver;
use App\Models\FarePreset;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Str;
use Tests\TestCase;

class FleetOperationsTest extends TestCase
{
    use RefreshDatabase;

    public function test_repeated_one_drop_events_are_idempotent_and_reconciled(): void
    {
        $driver = Driver::factory()->create();
        $headers = ['Authorization' => 'Bearer '.$driver->createToken('driver', ['driver'])->plainTextToken];
        FarePreset::query()->firstOrFail()->update(['one_drop_mmk' => 750]);
        $config = $this->getJson('/api/v1/driver/config', [...$headers, 'X-Fare-Model' => 'operations-v5'])
            ->assertOk()->json();
        $authorization = $config['fare_authorizations'][$config['default_fare_id']];
        $fare = json_decode(Crypt::decryptString($authorization), true, flags: JSON_THROW_ON_ERROR)['fare'];
        $this->assertSame(750, $fare['one_drop_mmk']);
        $id = (string) Str::uuid();
        $start = ['client_id' => $id, 'departed_at' => now()->toISOString(), 'fare_authorization' => $authorization];
        $this->postJson('/api/v1/driver/active-trips', $start, $headers)->assertOk();
        $this->postJson('/api/v1/driver/active-trips', $start, $headers)->assertOk();
        $events = [];
        for ($i = 0; $i < 3; $i++) {
            $events[] = ['event_id' => (string) Str::uuid(), 'type' => 'one_drop', 'label' => 'OneDrop',
                'amount_mmk' => 750, 'occurred_at' => now()->toISOString(), 'latitude' => 16.84,
                'longitude' => 96.15, 'accuracy_m' => 8, 'fix_status' => 'valid'];
        }
        $batch = ['charge_events' => $events, 'replace_events' => true, 'samples' => [
            ['sequence' => 1, 'latitude' => 16.84, 'longitude' => 96.15, 'accuracy_m' => 8, 'recorded_at' => now()->toISOString()],
        ]];
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/samples', $batch, $headers)->assertOk();
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/samples', $batch, $headers)->assertOk();
        $this->assertDatabaseCount('charge_events', 3);
        $this->assertDatabaseCount('location_samples', 1);
        $conflict = $batch;
        $conflict['charge_events'][0]['latitude'] = 17;
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/samples', $conflict, $headers)->assertConflict();
        $bad = $batch;
        $bad['charge_events'][0]['amount_mmk'] = 1;
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/samples', $bad, $headers)->assertUnprocessable();
        $this->assertDatabaseCount('charge_events', 3);

        $subtotal = $fare['base_fare'] + 2250;
        $total = intdiv($subtotal + $fare['rounding'] - 1, $fare['rounding']) * $fare['rounding'];
        $finish = [...$batch, 'client_id' => $id, 'started_at' => now()->subMinute()->toISOString(),
            'ended_at' => now()->toISOString(), 'distance_m' => 0, 'active_seconds' => 60,
            'waiting_seconds' => 0, 'total_mmk' => $total, 'fare_snapshot' => $fare,
            'fare_authorization' => $authorization,
            'extras' => array_fill(0, 3, ['label' => 'OneDrop', 'amount' => 750]),
            'breakdown' => ['base_mmk' => $fare['base_fare'], 'distance_mmk' => 0, 'waiting_mmk' => 0,
                'extras_mmk' => 2250, 'time_mmk' => 0, 'adjustment_mmk' => $total - $subtotal]];
        $badFinish = $finish;
        array_pop($badFinish['extras']);
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/finish', $badFinish, $headers)->assertUnprocessable();
        $tripId = $this->postJson('/api/v1/driver/active-trips/'.$id.'/finish', $finish, $headers)->assertOk()->json('id');
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/finish', $finish, $headers)->assertOk()->assertJsonPath('id', $tripId);
        $changedReplay = $finish;
        $changedReplay['charge_events'][0]['latitude'] = 17;
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/finish', $changedReplay, $headers)->assertConflict();
        $this->assertDatabaseCount('trips', 1);
        $this->assertDatabaseHas('active_trips', ['trip_id' => $tripId, 'status' => 'ended']);
    }

    public function test_tracking_is_scoped_to_the_driver_and_registration_requires_new_fields(): void
    {
        $driver = Driver::factory()->create();
        $other = Driver::factory()->create();
        $headers = ['Authorization' => 'Bearer '.$driver->createToken('driver', ['driver'])->plainTextToken];
        $config = $this->getJson('/api/v1/driver/config', [...$headers, 'X-Fare-Model' => 'operations-v5'])->assertOk()->json();
        $id = (string) Str::uuid();
        $this->postJson('/api/v1/driver/active-trips', ['client_id' => $id, 'departed_at' => now()->toISOString(),
            'fare_authorization' => $config['fare_authorizations'][$config['default_fare_id']]], $headers)->assertOk();
        $this->app['auth']->forgetGuards();
        $otherHeaders = ['Authorization' => 'Bearer '.$other->createToken('driver', ['driver'])->plainTextToken];
        $this->getJson('/api/v1/driver/active-trips/'.$id.'/samples', $otherHeaders)->assertNotFound();
        $this->postJson('/api/v1/driver/active-trips/'.$id.'/samples', ['samples' => []], $otherHeaders)->assertNotFound();
        $this->postJson('/api/v1/driver/register', ['name' => 'New Driver', 'phone' => '09999999999'])
            ->assertUnprocessable()->assertJsonValidationErrors(['address', 'car_type', 'vehicle_model', 'registration']);
    }
}
