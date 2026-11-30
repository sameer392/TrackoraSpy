<?php

use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DeviceController;
use App\Http\Controllers\Api\DeviceRegistrationController;
use App\Http\Controllers\Api\PairingCodeController;
use App\Http\Controllers\Api\SessionController;
use App\Http\Controllers\Api\SignalController;
use App\Http\Controllers\Api\TurnController;

Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);

// Called by a monitored device with the pairing code shown in the owner's app.
Route::post('/devices/register', [DeviceRegistrationController::class, 'register'])
    ->middleware('throttle:10,1');

Route::middleware('auth:sanctum')->group(function () {
    // Monitored device: report that it is online.
    Route::post('/devices/heartbeat', [DeviceRegistrationController::class, 'heartbeat']);
    Route::post('/devices/unregister', [DeviceRegistrationController::class, 'unregister']);
    Route::post('/devices/push-token', [DeviceRegistrationController::class, 'pushToken']);
    Route::get('/turn-credentials', [TurnController::class, 'credentials']);
    Route::get('/devices/active-sessions', [SignalController::class, 'activeForDevice']);

    // Live-view signaling: the device or the viewer who requested the session.
    Route::get('/sessions/{session}/signals', [SignalController::class, 'index']);
    Route::post('/sessions/{session}/signals', [SignalController::class, 'store']);

    // Account (owner or requester) endpoints. Device tokens are refused here.
    Route::middleware('account')->group(function () {
        Route::post('/logout', [AuthController::class, 'logout']);
        Route::get('/user', [AuthController::class, 'user']);

        Route::post('/pairing-codes', [PairingCodeController::class, 'store']);

        Route::prefix('devices')->group(function () {
            Route::get('/', [DeviceController::class, 'index']);
            Route::get('/{device}', [DeviceController::class, 'show']);
            Route::delete('/{device}', [DeviceController::class, 'destroy']);
        });

        Route::prefix('sessions')->group(function () {
            Route::get('/', [SessionController::class, 'index'])->name('sessions.index');
            Route::post('/', [SessionController::class, 'requestSession'])->name('sessions.store');
            Route::get('/{session}', [SessionController::class, 'show'])->name('sessions.show');
            Route::post('/{session}/accept', [SessionController::class, 'accept'])->name('sessions.accept');
            Route::post('/{session}/deny', [SessionController::class, 'deny'])->name('sessions.deny');
            Route::post('/{session}/end', [SessionController::class, 'end'])->name('sessions.end');
            Route::delete('/{session}', [SessionController::class, 'cancel'])->name('sessions.destroy');
        });
    });
});
