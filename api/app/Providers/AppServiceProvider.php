<?php

namespace App\Providers;

use App\Http\Middleware\MeasureRequests;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Foundation\Http\Events\RequestHandled;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        if (config('logging.request_performance')) {
            Event::listen(QueryExecuted::class, MeasureRequests::class.'@recordQuery');
            Event::listen(RequestHandled::class, MeasureRequests::class.'@recordResponse');
        }
    }
}
