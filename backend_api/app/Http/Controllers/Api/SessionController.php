<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\CameraSession;
use App\Models\AuditEvent;
use App\Models\FamilyDevice;
use App\Http\Requests\SessionRequest;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\DB;

class SessionController extends Controller
{
    /**
     * Request a session for an enrolled device.
     */
    public function requestSession(SessionRequest $request): JsonResponse
    {
        $user = Auth::user();
        $validated = $request->validated();

        $deviceId = $validated['device_id']
            ?? FamilyDevice::where('device_id', $validated['device_code'])->value('id');

        $device = FamilyDevice::find($deviceId);
        if (!$device) {
            return response()->json(['message' => 'Device not found'], 404);
        }

        // One pending request per device and requester; the owner answers the first.
        $alreadyPending = CameraSession::where('device_id', $device->id)
            ->where('requested_by_user_id', $user->id)
            ->where('status', 'requested')
            ->exists();
        if ($alreadyPending) {
            return response()->json([
                'message' => 'You already have a pending request for this device.',
            ], 409);
        }

        // Business rule: A request must reference an existing, non-revoked device.
        // Since revocation is 'destroy', we just need to check if it exists.
        // But we also need to ensure the device is currently 'active' or 'pending' if we want to be strict.
        // The prompt says "ensure revocation prevents new requests". 
        // If it's destroyed, it doesn't exist.

        // Let's check if the device is still in the system.
        // The SessionRequest validation already checks existence in 'family_devices'.

        $session = DB::transaction(function () use ($user, $deviceId) {
            return CameraSession::create([
                'device_id' => $deviceId,
                'requested_by_user_id' => $user->id,
                'status' => 'requested',
            ]);
        });

        // The owner watching their own device needs no approval step.
        if ($device->user_id === $user->id) {
            $session->update(['status' => 'active', 'started_at' => now()]);
            app(\App\Services\FcmSender::class)->notifyLiveView($device, $session);
            $this->logEvent($user->id, 'session_started', "Owner started live view for device: {$device->device_id}");
        } else {
            $this->logEvent($user->id, 'session_requested', "Requested session for device: {$device->device_id}");
        }

        return response()->json([
            'message' => 'Session requested successfully',
            'data' => $session
        ], 201);
    }

    /**
     * List session requests visible to the authenticated user.
    */
    public function index(): JsonResponse
    {
        $user = Auth::user();
        // Requests visible to the user: those they requested OR those for devices they own.
        $sessions = CameraSession::where('requested_by_user_id', $user->id)
            ->orWhereHas('device', function ($query) use ($user) {
                $query->where('user_id', $user->id);
            })
            ->get();

        return response()->json([
            'data' => $sessions
        ]);
    }
    /**
     * View an individual session request with authorization checks.
     */
    public function show(Request $request, CameraSession $session): JsonResponse
    {
        $this->authorize('view', $session);

        return response()->json([
            'data' => $session
        ]);
    }

    /**
     * Accept a pending session request by the authorized device owner.
     */
    public function accept(Request $request, CameraSession $session): JsonResponse
    {
        $this->authorize('accept', $session);

        if ($session->status !== 'requested') {
            return response()->json(['message' => 'Session is not in requested state'], 400);
        }

        $session->update([
            'status' => 'active',
            'started_at' => now(),
        ]);

        $this->logEvent(Auth::id(), 'session_accepted', "Accepted session for device: {$session->device_id}");
        app(\App\Services\FcmSender::class)->notifyLiveView($session->device, $session);

        return response()->json([
            'message' => 'Session accepted successfully',
            'data' => $session
        ]);
    }

    /**
     * Deny a pending session request by the authorized device owner.
     */
    public function deny(Request $request, CameraSession $session): JsonResponse
    {
        $this->authorize('deny', $session);

        if ($session->status !== 'requested') {
            return response()->json(['message' => 'Session is not in requested state'], 400);
        }

        $session->update([
            'status' => 'denied',
        ]);

        $this->logEvent(Auth::id(), 'session_denied', "Denied session for device: {$session->device_id}");

        return response()->json([
            'message' => 'Session denied successfully',
            'data' => $session
        ]);
    }

    /**
     * End an active session when authorized.
     */
    public function end(Request $request, CameraSession $session): JsonResponse
    {
        $this->authorize('end', $session);

        if ($session->status !== 'active') {
            return response()->json(['message' => 'Session is not active'], 400);
        }

        $session->update([
            'status' => 'ended',
            'ended_at' => now(),
        ]);

        $this->logEvent(Auth::id(), 'session_ended', "Ended session for device: {$session->device_id}");

        return response()->json([
            'message' => 'Session ended successfully',
            'data' => $session
        ]);
    }

    /**
     * Cancel an eligible pending request by its requester.
     */
    public function cancel(Request $request, CameraSession $session): JsonResponse
    {
        $this->authorize('cancel', $session);

        if ($session->status !== 'requested') {
            return response()->json(['message' => 'Session is not in requested state'], 400);
        }

        $session->update([
            'status' => 'ended',
            'ended_at' => now(),
        ]);

        $this->logEvent(Auth::id(), 'session_cancelled', "Cancelled session request for device: {$session->device_id}");

        return response()->json([
            'message' => 'Session request cancelled successfully',
            'data' => $session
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

