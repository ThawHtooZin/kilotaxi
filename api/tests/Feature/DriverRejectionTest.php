<?php

namespace Tests\Feature;

use App\Models\Driver;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class DriverRejectionTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_reject_a_pending_registration(): void
    {
        $driver = Driver::factory()->create([
            'enabled' => false,
            'registration_pending' => true,
            'login_phone' => '959123456789',
            'password' => Hash::make('driver-password'),
        ]);
        $admin = User::factory()->admin()->create();
        $headers = ['Authorization' => 'Bearer '.$admin->createToken('admin', ['admin'])->plainTextToken];
        $this->postJson('/api/v1/admin/drivers/'.$driver->id.'/reject')->assertUnauthorized();
        $this->postJson('/api/v1/admin/drivers/'.$driver->id.'/reject', ['reason' => 'Photo unclear'], $headers)
            ->assertOk()->assertJsonPath('registration_pending', false)
            ->assertJsonPath('registration_rejection_reason', 'Photo unclear');
        $this->assertNotNull($driver->fresh()->registration_rejected_at);
        $this->app['auth']->forgetGuards();
        $this->postJson('/api/v1/driver/login', [
            'phone' => '09123456789', 'password' => 'driver-password',
        ], ['X-Fare-Model' => 'schedules-v3'])->assertForbidden();
        $this->app['auth']->forgetGuards();
        $this->patchJson('/api/v1/admin/drivers/'.$driver->id, ['enabled' => true], $headers)
            ->assertOk()->assertJsonPath('registration_rejected_at', null);
    }
}
