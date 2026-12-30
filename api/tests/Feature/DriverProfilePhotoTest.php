<?php

namespace Tests\Feature;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class DriverProfilePhotoTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_create_and_replace_a_driver_photo_in_the_same_request(): void
    {
        Storage::fake('local');
        $admin = User::factory()->admin()->create();
        $headers = [
            'Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken,
            'Accept' => 'application/json',
        ];
        $fields = [
            'address' => 'Yangon', 'car_type' => 'Oil', 'vehicle_model' => 'Toyota', 'registration' => 'YGN-1234',
            'name' => 'Photo Driver', 'phone' => '09123456789',
            'password' => 'driver-password',
        ];
        $this->post('/api/v1/admin/drivers', [
            ...$fields, 'profile_photo' => UploadedFile::fake()->image('invalid.jpg')->size(6000),
        ], $headers)->assertUnprocessable()->assertJsonValidationErrors('profile_photo');
        $this->assertDatabaseCount('drivers', 0);

        $id = $this->post('/api/v1/admin/drivers', [
            ...$fields, 'profile_photo' => UploadedFile::fake()->image('driver.jpg'),
        ], $headers)->assertCreated()->assertJsonPath('has_profile_photo', true)->json('id');
        $oldPath = Driver::findOrFail($id)->profile_photo_path;
        Storage::disk('local')->assertExists($oldPath);
        $this->post('/api/v1/admin/drivers/'.$id, [
            '_method' => 'PATCH', 'name' => 'Updated Driver',
            'profile_photo' => UploadedFile::fake()->image('replacement.png'),
        ], $headers)->assertOk()->assertJsonPath('name', 'Updated Driver');
        $newPath = Driver::findOrFail($id)->profile_photo_path;
        Storage::disk('local')->assertExists($newPath);
        Storage::disk('local')->assertMissing($oldPath);
        $this->get('/api/v1/admin/drivers/'.$id.'/photo', $headers)->assertOk();

        $trip = Driver::findOrFail($id)->trips()->create([
            'client_id' => (string) Str::uuid(),
            'started_at' => now()->subMinutes(10), 'ended_at' => now(),
            'distance_m' => 1000, 'active_seconds' => 600, 'waiting_seconds' => 0,
            'total_mmk' => 2000, 'breakdown' => [], 'extras' => [],
            'fare_snapshot' => [], 'route_points' => [], 'status' => 'completed',
        ]);
        $this->getJson('/api/v1/admin/trips/'.$trip->id, $headers)
            ->assertOk()->assertJsonPath('driver.has_profile_photo', true)
            ->assertJsonMissingPath('driver.profile_photo_path');
        $this->getJson('/api/v1/admin/trips', $headers)
            ->assertOk()->assertJsonPath('data.0.driver.has_profile_photo', true)
            ->assertJsonMissingPath('data.0.driver.profile_photo_path');

    }

    public function test_registration_requires_a_photo_and_keeps_it_private(): void
    {
        Storage::fake('local');
        $registration = [
            'address' => 'Yangon', 'car_type' => 'Oil', 'vehicle_model' => 'Toyota', 'registration' => 'YGN-1234',
            'name' => 'Test Driver',
            'phone' => '09123456789',
            'password' => 'driver-password',
            'password_confirmation' => 'driver-password',
        ];
        $this->postJson('/api/v1/driver/register', $registration)
            ->assertUnprocessable()->assertJsonValidationErrors('profile_photo');
        $this->post('/api/v1/driver/register', [
            ...$registration,
            'profile_photo' => UploadedFile::fake()->image('driver.jpg'),
        ], ['Accept' => 'application/json'])->assertCreated();

        $driver = Driver::where('login_phone', '959123456789')->firstOrFail();
        Storage::disk('local')->assertExists($driver->profile_photo_path);
        $this->assertArrayNotHasKey('profile_photo_path', $driver->toArray());
        $this->assertTrue($driver->has_profile_photo);
        $this->assertTrue($driver->registration_pending);
        $this->getJson('/api/v1/admin/drivers/'.$driver->id.'/photo')->assertUnauthorized();

        $admin = User::factory()->admin()->create();
        $headers = ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
        $this->get('/api/v1/admin/drivers/'.$driver->id.'/photo', $headers)->assertOk();
    }
}
