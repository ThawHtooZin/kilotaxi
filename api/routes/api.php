<?php

use App\Http\Controllers\AdminAccountController;
use App\Http\Controllers\AdminFleetController;
use App\Http\Controllers\AdminLiveTripController;
use App\Http\Controllers\DriverActiveTripController;
use App\Http\Controllers\DriverFleetController;
use App\Http\Controllers\DriverPhotoController;
use App\Http\Controllers\FareTimeRuleController;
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
    Route::post('/driver/register', [FleetAuthController::class, 'registerDriver'])->middleware('throttle:5,1');

    Route::prefix('admin')->middleware(['auth:sanctum', FleetAccess::class.':admin'])->group(function () {
        Route::get('/me', [FleetAuthController::class, 'adminProfile']);
        Route::post('/logout', [FleetAuthController::class, 'logout']);
        Route::get('/accounts', [AdminAccountController::class, 'index']);
        Route::post('/accounts', [AdminAccountController::class, 'store']);
        Route::patch('/accounts/{admin}', [AdminAccountController::class, 'update']);
        Route::delete('/accounts/{admin}', [AdminAccountController::class, 'destroy']);
        Route::get('/live-trips', [AdminLiveTripController::class, 'index']);
        Route::get('/live-trips/{activeTrip}/route', [AdminLiveTripController::class, 'route']);
        Route::get('/overview', [AdminFleetController::class, 'overview']);
        Route::get('/drivers', [AdminFleetController::class, 'drivers']);
        Route::post('/drivers', [AdminFleetController::class, 'createDriver']);
        Route::get('/drivers/{driver}', [AdminFleetController::class, 'driver']);
        Route::get('/drivers/{driver}/photo', [DriverPhotoController::class, 'admin']);
        Route::post('/drivers/{driver}/photo', [DriverPhotoController::class, 'update']);
        Route::post('/drivers/{driver}/reject', [AdminFleetController::class, 'rejectDriver']);
        Route::patch('/drivers/{driver}', [AdminFleetController::class, 'updateDriver']);
        Route::delete('/drivers/{driver}', [AdminFleetController::class, 'deleteDriver']);
        Route::get('/trips', [AdminFleetController::class, 'trips']);
        Route::post('/trips/bulk-delete', [AdminFleetController::class, 'deleteTrips']);
        Route::get('/trips/{trip}', [AdminFleetController::class, 'trip']);
        Route::delete('/trips/{trip}', [AdminFleetController::class, 'deleteTrip']);
        Route::get('/trips/{trip}/route', [TripRouteController::class, 'show'])->middleware('throttle:20,1');
        Route::get('/fares', [AdminFleetController::class, 'fares']);
        Route::post('/fares', [AdminFleetController::class, 'createFare']);
        Route::patch('/fares/{fare}', [AdminFleetController::class, 'updateFare']);
        Route::delete('/fares/{fare}', [AdminFleetController::class, 'deleteFare']);
        Route::get('/fare-time-rules', [FareTimeRuleController::class, 'index']);
        Route::post('/fare-time-rules', [FareTimeRuleController::class, 'store']);
        Route::patch('/fare-time-rules/{rule}', [FareTimeRuleController::class, 'update']);
        Route::delete('/fare-time-rules/{rule}', [FareTimeRuleController::class, 'destroy']);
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
        Route::get('/photo', [DriverPhotoController::class, 'own']);
        Route::post('/logout', [FleetAuthController::class, 'logout']);
        Route::post('/active-trips', [DriverActiveTripController::class, 'start']);
        Route::get('/active-trips/{clientId}/samples', [DriverActiveTripController::class, 'recordedSamples'])->whereUuid('clientId');
        Route::post('/active-trips/{clientId}/samples', [DriverActiveTripController::class, 'samples'])->whereUuid('clientId');
        Route::post('/active-trips/{clientId}/finish', [DriverActiveTripController::class, 'finish'])->whereUuid('clientId');
        Route::post('/trips', [DriverFleetController::class, 'submitTrip']);
        Route::get('/trips', [DriverFleetController::class, 'history']);
        Route::get('/trips/{clientId}/points', [DriverFleetController::class, 'tripPoints'])->whereUuid('clientId');
        Route::get('/tools', [FleetToolsController::class, 'driverTools']);
        Route::post('/announcements/{announcement}/read', [FleetToolsController::class, 'readAnnouncement'])->whereNumber('announcement');
    });
});
