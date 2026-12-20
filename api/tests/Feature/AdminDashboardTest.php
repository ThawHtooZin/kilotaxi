<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\File;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Tests\TestCase;

class AdminDashboardTest extends TestCase
{
    public function test_admin_serves_the_built_dashboard(): void
    {
        $originalPublicPath = $this->app->publicPath();
        $publicPath = sys_get_temp_dir().'/kilo-dashboard-'.Str::uuid();
        File::makeDirectory($publicPath.'/dashboard', 0755, true);
        File::put($publicPath.'/dashboard/index.html', '<!doctype html><title>Kilo Taxi</title>');
        $this->app->usePublicPath($publicPath);

        try {
            $response = $this->get('/admin')->assertOk()
                ->assertHeader('X-Content-Type-Options', 'nosniff')
                ->assertHeader('X-Frame-Options', 'DENY');

            $this->assertInstanceOf(BinaryFileResponse::class, $response->baseResponse);
            $this->assertSame($publicPath.'/dashboard/index.html', $response->baseResponse->getFile()->getPathname());
        } finally {
            $this->app->usePublicPath($originalPublicPath);
            File::deleteDirectory($publicPath);
        }
    }

    public function test_admin_returns_unavailable_when_the_dashboard_is_missing(): void
    {
        $originalPublicPath = $this->app->publicPath();
        $this->app->usePublicPath(sys_get_temp_dir().'/kilo-missing-'.Str::uuid());

        try {
            $this->get('/admin')->assertServiceUnavailable();
        } finally {
            $this->app->usePublicPath($originalPublicPath);
        }
    }
}
