<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminAuthenticationTest extends TestCase
{
    use RefreshDatabase;

    public function test_dashboard_requires_an_admin_session(): void
    {
        $admin = User::factory()->admin()->create(['email' => 'admin@example.com']);

        $this->getJson('/api/v1/admin/overview')->assertUnauthorized();
        $this->get('/api/v1/admin/overview')->assertUnauthorized()->assertJsonPath('message', 'Unauthenticated.');
        $this->postJson('/api/v1/admin/login', [
            'email' => $admin->email, 'password' => 'incorrect',
        ])->assertUnauthorized();

        $login = $this->postJson('/api/v1/admin/login', [
            'email' => 'ADMIN@example.com', 'password' => 'password',
        ])->assertOk()->assertJsonPath('email', $admin->email)->json();

        $headers = ['Authorization' => 'Bearer '.$login['token']];
        $this->getJson('/api/v1/admin/me', $headers)->assertOk()->assertJsonPath('name', $admin->name);
        $this->assertNotNull($admin->tokens()->first()->expires_at);

        $admin->forceFill(['is_admin' => false])->save();
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/admin/overview', $headers)->assertForbidden();
    }

    public function test_non_admin_users_cannot_sign_in_or_use_admin_tokens(): void
    {
        $user = User::factory()->create();

        $this->postJson('/api/v1/admin/login', [
            'email' => $user->email, 'password' => 'password',
        ])->assertUnauthorized();

        $token = $user->createToken('test', ['admin'])->plainTextToken;
        $this->getJson('/api/v1/admin/me', ['Authorization' => 'Bearer '.$token])->assertForbidden();
    }

    public function test_signing_out_revokes_the_token(): void
    {
        $admin = User::factory()->admin()->create();
        $token = $admin->createToken('admin dashboard', ['admin'])->plainTextToken;
        $headers = ['Authorization' => 'Bearer '.$token];

        $this->postJson('/api/v1/admin/logout', [], $headers)->assertOk();
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/admin/me', $headers)->assertUnauthorized();
    }
}
