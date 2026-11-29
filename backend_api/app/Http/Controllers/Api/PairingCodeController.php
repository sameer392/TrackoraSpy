<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditEvent;
use App\Models\PairingCode;
use App\Support\Codes;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PairingCodeController extends Controller
{
    /** Codes stop working this many minutes after they are created. */
    private const LIFETIME_MINUTES = 10;

    /**
     * Create a one-time code that a monitored device can use to register
     * itself under the signed-in account.
     */
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        $code = Codes::random(8);
        $expiresAt = now()->addMinutes(self::LIFETIME_MINUTES);

        PairingCode::create([
            'user_id' => $user->id,
            'code_hash' => Codes::hash($code),
            'expires_at' => $expiresAt,
        ]);

        AuditEvent::create([
            'user_id' => $user->id,
            'action' => 'pairing_code_created',
            'description' => 'Created a device pairing code',
            'ip_address' => $request->ip(),
            'user_agent' => $request->userAgent(),
        ]);

        return response()->json([
            'data' => [
                'code' => Codes::display($code),
                'expires_at' => $expiresAt->toIso8601String(),
            ],
        ], 201);
    }
}
