<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\CameraSession;
use App\Models\FamilyDevice;
use App\Models\SessionSignal;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Relays WebRTC signaling between the monitored device (camera) and the
 * viewer who requested the session.
 */
class SignalController extends Controller
{
    /** Devices ask this for sessions they should start streaming. */
    public function activeForDevice(Request $request): JsonResponse
    {
        $device = $request->user();
        if (! $device instanceof FamilyDevice) {
            return response()->json(['message' => 'This action needs a device token.'], 403);
        }

        $sessions = CameraSession::where('device_id', $device->id)
            ->where('status', 'active')
            ->get(['id', 'requested_by_user_id', 'started_at']);

        return response()->json(['data' => $sessions]);
    }

    /** Sends an offer, answer, or ICE candidate for an active session. */
    public function store(Request $request, CameraSession $session): JsonResponse
    {
        $validated = $request->validate([
            'type' => ['required', 'in:offer,answer,candidate,hello'],
            'payload' => ['required', 'string', 'max:20000'],
        ]);

        $role = $this->roleFor($request, $session);
        if ($role === null) {
            return response()->json(['message' => 'You are not part of this session.'], 403);
        }
        if ($session->status !== 'active') {
            return response()->json(['message' => 'Session is not active.'], 400);
        }

        $signal = SessionSignal::create([
            'camera_session_id' => $session->id,
            'from_role' => $role,
            'type' => $validated['type'],
            'payload' => $validated['payload'],
        ]);

        return response()->json(['data' => ['id' => $signal->id]], 201);
    }

    /**
     * Returns messages sent by the other side, after the id given in
     * `after`, so each side only reads what is new.
     */
    public function index(Request $request, CameraSession $session): JsonResponse
    {
        $role = $this->roleFor($request, $session);
        if ($role === null) {
            return response()->json(['message' => 'You are not part of this session.'], 403);
        }

        $otherRole = $role === 'device' ? 'viewer' : 'device';
        $signals = SessionSignal::where('camera_session_id', $session->id)
            ->where('from_role', $otherRole)
            ->where('id', '>', (int) $request->query('after', 0))
            ->orderBy('id')
            ->get(['id', 'type', 'payload']);

        return response()->json(['data' => $signals]);
    }

    /** Returns 'device' or 'viewer' for the caller, or null if not a party. */
    private function roleFor(Request $request, CameraSession $session): ?string
    {
        $caller = $request->user();

        if ($caller instanceof FamilyDevice && $caller->id === $session->device_id) {
            return 'device';
        }
        if ($caller instanceof User && $caller->id === $session->requested_by_user_id) {
            return 'viewer';
        }

        return null;
    }
}
