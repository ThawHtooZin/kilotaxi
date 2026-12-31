<?php

namespace Tests\Feature;

use App\Providers\AppServiceProvider;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

class RequestPerformanceTest extends TestCase
{
    public function test_it_measures_successful_and_rejected_requests_without_logging_payloads(): void
    {
        config(['logging.request_performance' => true]);
        $this->app->make(AppServiceProvider::class, ['app' => $this->app])->boot();

        Route::post('/api/performance-test/{id}', function () {
            DB::select('select 1');

            return response()->json(['ok' => true]);
        });

        $records = [];
        Log::shouldReceive('channel')->with('request_performance')->twice()->andReturnSelf();
        Log::shouldReceive('info')->withArgs(function ($message, $context) use (&$records) {
            $records[] = $context;

            return $message === 'http_request';
        })->twice();

        $this->postJson('/api/performance-test/private-driver-id', [
            'samples' => [['latitude' => 16.84123]],
            'token' => 'private-token',
        ])->assertOk();
        $this->getJson('/api/v1/driver/config')->assertUnauthorized();

        $this->assertSame('api/performance-test/{id}', $records[0]['route']);
        $this->assertSame(1, $records[0]['samples']);
        $this->assertSame(1, $records[0]['db_queries']);
        $this->assertGreaterThan(0, $records[0]['php_peak_bytes']);
        $this->assertSame(11, $records[0]['response_body_bytes']);
        $this->assertSame(401, $records[1]['status']);
        $this->assertSame(0, $records[1]['db_queries']);
        $this->assertStringNotContainsString('private-', json_encode($records));
        $this->assertStringNotContainsString('16.84123', json_encode($records));
    }
}
