<?php

use App\Http\Controllers\AdminFleetController;
use App\Http\Controllers\DriverFleetController;
use App\Http\Controllers\FleetAuthController;
use App\Http\Controllers\FleetToolsController;
use App\Http\Controllers\TripRouteController;
use App\Http\Middleware\FleetAccess;
use Illuminate\Support\Facades\Route;

Route::get('/health', fn () => response()->json(['status' => 'ok']));

Route::prefix('v1')->group(function () {
    Route::get('/contact', [DriverFleetController::class, 'contact']);
    Route::post('/admin/login', [FleetAuthController::class, 'login'])->middleware('throttle:5,1');
    Route::post('/driver/login', [FleetAuthController::class, 'driverLogin'])->middleware('throttle:10,1');

    Route::prefix('admin')->middleware(['auth:sanctum', FleetAccess::class.':admin'])->group(function () {
        Route::get('/me', [FleetAuthController::class, 'adminProfile']);
        Route::post('/logout', [FleetAuthController::class, 'logout']);
        Route::get('/overview', [AdminFleetController::class, 'overview']);
        Route::get('/drivers', [AdminFleetController::class, 'drivers']);
        Route::post('/drivers', [AdminFleetController::class, 'createDriver']);
        Route::get('/drivers/{driver}', [AdminFleetController::class, 'driver']);
        Route::patch('/drivers/{driver}', [AdminFleetController::class, 'updateDriver']);
        Route::delete('/drivers/{driver}', [AdminFleetController::class, 'deleteDriver']);
        Route::get('/trips', [AdminFleetController::class, 'trips']);
        Route::get('/trips/{trip}', [AdminFleetController::class, 'trip']);
        Route::get('/trips/{trip}/route', [TripRouteController::class, 'show'])->middleware('throttle:20,1');
        Route::get('/fares', [AdminFleetController::class, 'fares']);
        Route::post('/fares', [AdminFleetController::class, 'createFare']);
        Route::patch('/fares/{fare}', [AdminFleetController::class, 'updateFare']);
        Route::get('/extra-charges', [AdminFleetController::class, 'extraCharges']);
        Route::post('/extra-charges', [AdminFleetController::class, 'createExtraCharge']);
        Route::patch('/extra-charges/{charge}', [AdminFleetController::class, 'updateExtraCharge'])->whereNumber('charge');
        Route::delete('/extra-charges/{charge}', [AdminFleetController::class, 'deleteExtraCharge'])->whereNumber('charge');
        Route::get('/settings', [AdminFleetController::class, 'settings']);
        Route::patch('/settings', [AdminFleetController::class, 'updateSettings']);
        Route::get('/wallets', [FleetToolsController::class, 'wallets']);
        Route::post('/wallets', [FleetToolsController::class, 'adjustWallet']);
        Route::get('/policy', [FleetToolsController::class, 'policy']);
        Route::patch('/policy', [FleetToolsController::class, 'updatePolicy']);
        Route::get('/announcements', [FleetToolsController::class, 'announcements']);
        Route::post('/announcements', [FleetToolsController::class, 'saveAnnouncement']);
        Route::patch('/announcements/{announcement}', [FleetToolsController::class, 'saveAnnouncement'])->whereNumber('announcement');
        Route::delete('/announcements/{announcement}', [FleetToolsController::class, 'deleteAnnouncement'])->whereNumber('announcement');
    });

    Route::prefix('driver')->middleware(['auth:sanctum', FleetAccess::class.':driver'])->group(function () {
        Route::get('/config', [DriverFleetController::class, 'config']);
        Route::post('/logout', [FleetAuthController::class, 'logout']);
        Route::post('/trips', [DriverFleetController::class, 'submitTrip']);
        Route::get('/trips', [DriverFleetController::class, 'history']);
        Route::get('/trips/{clientId}/points', [DriverFleetController::class, 'tripPoints'])->whereUuid('clientId');
        Route::get('/tools', [FleetToolsController::class, 'driverTools']);
        Route::post('/announcements/{announcement}/read', [FleetToolsController::class, 'readAnnouncement'])->whereNumber('announcement');
    });
});
