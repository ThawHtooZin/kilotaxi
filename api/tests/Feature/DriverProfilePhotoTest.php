<?php

namespace Tests\Feature;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class DriverProfilePhotoTest extends TestCase
{
    use RefreshDatabase;

    public function test_registration_requires_a_photo_and_keeps_it_private(): void
    {
        Storage::fake('local');
        $registration = [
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
