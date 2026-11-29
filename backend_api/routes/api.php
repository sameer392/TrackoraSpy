<?php

use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DeviceController;
use App\Http\Controllers\Api\SessionController;

Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/user', [AuthController::class, 'user']);

    Route::prefix('devices')->group(function () {
        Route::get('/', [DeviceController::class, 'index']);
        Route::post('/', [DeviceController::class, 'store']);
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
