<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditEvent;
use App\Models\FamilyDevice;
use App\Models\PairingCode;
use App\Support\Codes;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Endpoints used by the monitored device itself: registering with a pairing
 * code, and reporting that it is still alive.
 */
class DeviceRegistrationController extends Controller
{
    /**
     * Register this device under the account that issued the pairing code.
     * Returns a token the device uses for its own requests.
     */
    public function register(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'pairing_code' => ['required', 'string', 'max:20'],
            'device_name' => ['required', 'string', 'max:255'],
        ]);

        $hash = Codes::hash(Codes::normalize($validated['pairing_code']));

        $device = DB::transaction(function () use ($hash, $validated, $request) {
            // Lock the code row so two devices cannot use the same code.
            $pairing = PairingCode::where('code_hash', $hash)
                ->whereNull('used_at')
                ->where('expires_at', '>', now())
                ->lockForUpdate()
                ->first();

            if ($pairing === null) {
                return null;
            }

            $pairing->update(['used_at' => now()]);

            $device = FamilyDevice::create([
                'user_id' => $pairing->user_id,
                'device_name' => $validated['device_name'],
                'device_id' => $this->newDeviceId(),
                'status' => 'active',
                'last_seen_at' => now(),
            ]);

            AuditEvent::create([
                'user_id' => $pairing->user_id,
                'action' => 'device_registered',
                'description' => "Registered device: {$device->device_id}",
                'ip_address' => $request->ip(),
                'user_agent' => $request->userAgent(),
            ]);

            return $device;
        });

        if ($device === null) {
            throw ValidationException::withMessages([
                'pairing_code' => ['The pairing code is invalid, has expired, or was already used.'],
            ]);
        }

        $token = $device->createToken('device', ['device'])->plainTextToken;

        return response()->json([
            'message' => 'Device registered successfully',
            'token' => $token,
            'device' => [
                'id' => $device->id,
                'device_name' => $device->device_name,
                'device_id' => $device->device_id,
            ],
        ], 201);
    }

    /**
     * Called periodically by the monitored device so the owner can see it
     * is online.
     */
    public function heartbeat(Request $request): JsonResponse
    {
        $device = $request->user();
        if (! $device instanceof FamilyDevice) {
            return response()->json(['message' => 'This action needs a device token.'], 403);
        }

        $device->update(['last_seen_at' => now()]);

        return response()->json([
            'message' => 'OK',
            'last_seen_at' => $device->last_seen_at->toIso8601String(),
        ]);
    }

    /** Generates a device ID such as DEV-7KQ2M9XB that no device uses yet. */
    private function newDeviceId(): string
    {
        do {
            $id = 'DEV-'.Codes::random(8);
        } while (FamilyDevice::where('device_id', $id)->exists());

        return $id;
    }
}
