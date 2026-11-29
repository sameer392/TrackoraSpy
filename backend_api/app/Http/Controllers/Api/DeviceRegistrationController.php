<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditEvent;
use App\Models\CameraSession;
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

    /**
     * The monitored phone registers its Firebase token, so the server can wake
     * it when a live view starts.
     */
    public function pushToken(Request $request): JsonResponse
    {
        $device = $request->user();
        if (! $device instanceof FamilyDevice) {
            return response()->json(['message' => 'This action needs a device token.'], 403);
        }

        $validated = $request->validate([
            'push_token' => ['required', 'string', 'max:512'],
        ]);
        $device->update(['push_token' => $validated['push_token']]);

        return response()->json(['message' => 'Push token saved']);
    }

    /** Generates a device ID such as DEV-7KQ2M9XB that no device uses yet. */
    private function newDeviceId(): string
    {
        do {
            $id = 'DEV-'.Codes::random(8);
        } while (FamilyDevice::where('device_id', $id)->exists());

        return $id;
    }

    /**
     * Called by the monitored phone when its owner stops monitoring it. The
     * device is marked inactive and its token is revoked, so the owner sees
     * it as inactive and it can no longer check in.
     */
    public function unregister(Request $request): JsonResponse
    {
        $device = $request->user();
        if (! $device instanceof FamilyDevice) {
            return response()->json(['message' => 'This action needs a device token.'], 403);
        }

        $device->update(['status' => 'inactive']);

        // Stopping monitoring ends any live view that was running or waiting.
        CameraSession::where('device_id', $device->id)
            ->whereIn('status', ['requested', 'active'])
            ->update(['status' => 'ended', 'ended_at' => now()]);
        $device->tokens()->delete();

        AuditEvent::create([
            'user_id' => $device->user_id,
            'action' => 'device_unregistered',
            'description' => "Device stopped monitoring: {$device->device_id}",
            'ip_address' => $request->ip(),
            'user_agent' => $request->userAgent(),
        ]);

        return response()->json(['message' => 'Device unregistered']);
    }
}
