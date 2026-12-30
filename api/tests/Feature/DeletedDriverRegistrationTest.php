<?php

namespace Tests\Feature;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class DeletedDriverRegistrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_rejected_then_deleted_driver_can_register_again(): void
    {
        Storage::fake('local');
        $admin = User::factory()->admin()->create();
        $headers = ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
        $driver = Driver::factory()->create([
            'phone' => '09123456789', 'login_phone' => '959123456789',
            'registration' => 'YGN-1234', 'enabled' => false, 'registration_pending' => true,
            'profile_photo_path' => 'driver-photos/old.jpg',
        ]);
        Storage::disk('local')->put('driver-photos/old.jpg', 'photo');
        $driver->createToken('old', ['driver']);
        $trip = $driver->trips()->create([
            'client_id' => (string) Str::uuid(), 'started_at' => now()->subMinutes(5), 'ended_at' => now(),
            'distance_m' => 1000, 'active_seconds' => 300, 'waiting_seconds' => 0,
            'total_mmk' => 2200, 'breakdown' => [], 'extras' => [], 'fare_snapshot' => [], 'status' => 'completed',
        ]);
        $entry = DB::table('wallet_entries')->insertGetId([
            'driver_id' => $driver->id, 'wallet_id' => $driver->wallet->id,
            'trip_id' => $trip->id, 'amount' => -100, 'reason' => 'Trip commission',
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $this->postJson('/api/v1/admin/drivers/'.$driver->id.'/reject', [], $headers)->assertOk();
        $this->deleteJson('/api/v1/admin/drivers/'.$driver->id, [], $headers)->assertOk();
        $this->assertDatabaseMissing('drivers', ['id' => $driver->id]);
        $this->assertDatabaseMissing('driver_wallets', ['driver_id' => $driver->id]);
        $this->assertDatabaseMissing('personal_access_tokens', ['tokenable_id' => $driver->id, 'tokenable_type' => Driver::class]);
        Storage::disk('local')->assertMissing('driver-photos/old.jpg');
        $this->assertDatabaseHas('trips', [
            'id' => $trip->id, 'driver_id' => null, 'driver_registration' => 'YGN-1234',
        ]);
        $this->assertDatabaseHas('wallet_entries', [
            'id' => $entry, 'driver_id' => null, 'wallet_id' => null, 'driver_registration' => 'YGN-1234',
        ]);

        $this->app['auth']->forgetGuards();
        $this->post('/api/v1/driver/register', [
            'address' => 'Yangon', 'car_type' => 'Oil', 'vehicle_model' => 'Toyota',
            'name' => 'New Driver', 'phone' => '09123456789', 'registration' => 'YGN-1234',
            'password' => 'driver-password', 'password_confirmation' => 'driver-password',
            'profile_photo' => UploadedFile::fake()->image('driver.jpg'),
        ], ['Accept' => 'application/json'])->assertCreated();
        $this->assertDatabaseHas('drivers', ['login_phone' => '959123456789', 'registration' => 'YGN-1234', 'deleted_at' => null]);
    }

    public function test_migration_releases_legacy_soft_deleted_registrations(): void
    {
        $migration = require database_path('migrations/2026_12_30_000001_permanently_delete_driver_accounts.php');
        $driver = Driver::factory()->create(['registration' => 'OLD-1234', 'login_phone' => '959123456789']);
        $driver->delete();
        $migration->purgeLegacyAccounts();
        $this->assertDatabaseMissing('drivers', ['id' => $driver->id]);
    }
}
