<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Issues short-lived TURN credentials, so the app never holds the long-term
 * secret. Used by the viewer and the monitored phone during live view.
 */
class TurnController extends Controller
{
    public function credentials(Request $request): JsonResponse
    {
        $host = config('services.turn.host');
        $secret = config('services.turn.secret');
        $port = config('services.turn.port', 3478);
        $ttl = config('services.turn.ttl', 3600);

        $stun = ['urls' => 'stun:stun.l.google.com:19302'];
        if (! $host || ! $secret) {
            return response()->json(['iceServers' => [$stun]]);
        }

        // Standard TURN REST scheme: username is "expiry:id", password is an HMAC of it.
        $username = (time() + $ttl).':'.($request->user()?->id ?? 'anon');
        $credential = base64_encode(hash_hmac('sha1', $username, $secret, true));

        return response()->json([
            'iceServers' => [
                $stun,
                [
                    'urls' => [
                        "turn:{$host}:{$port}?transport=udp",
                        "turn:{$host}:{$port}?transport=tcp",
                    ],
                    'username' => $username,
                    'credential' => $credential,
                ],
            ],
            'ttl' => $ttl,
        ]);
    }
}
