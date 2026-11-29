<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\FamilyDevice;
use App\Models\AuditEvent;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Gate;

class DeviceController extends Controller
{
    /**
     * List all devices owned by the authenticated user.
     */
    public function index(): JsonResponse
    {
        $user = Auth::user();
        $devices = $user->familyDevices; // Assuming relationship is defined

        return response()->json([
            'data' => $devices
        ]);
    }

    /**
     * Get details for a specific device.
     */
    public function show(Request $request, FamilyDevice $device): JsonResponse
    {
        $this->authorize('view', $device);

        return response()->json([
            'data' => $device
        ]);
    }

    /**
     * Revoke a device.
     */
    public function destroy(Request $request, FamilyDevice $device): JsonResponse
    {
        $this->authorize('delete', $device);

        $device->delete();

        $this->logEvent(Auth::id(), 'device_revocation', "Revoked device: {$device->device_id}");

        return response()->json([
            'message' => 'Device revoked successfully'
        ]);
    }

    /**
     * Log an audit event.
     */
    private function logEvent(int $userId, string $action, string $description): void
    {
        AuditEvent::create([
            'user_id' => $userId,
            'action' => $action,
            'description' => $description,
            'ip_address' => request()->ip(),
            'user_agent' => request()->userAgent(),
        ]);
    }
}
