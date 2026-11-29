<?php

namespace App\Services;

use App\Models\CameraSession;
use App\Models\FamilyDevice;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;

/**
 * Sends high-priority Firebase Cloud Messaging messages to monitored phones.
 *
 * Uses the FCM HTTP v1 API directly, with a short-lived OAuth token signed by
 * the service account key in FIREBASE_CREDENTIALS. Nothing is sent when the
 * device has no push token or the key is not configured.
 */
class FcmSender
{
    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
    private const TOKEN_URL = 'https://oauth2.googleapis.com/token';

    /** Wakes the device so it opens the app and starts the camera for a session. */
    public function notifyLiveView(FamilyDevice $device, CameraSession $session): bool
    {
        if (empty($device->push_token)) {
            return false;
        }

        return $this->send($device->push_token, [
            'type' => 'live_view',
            'session_id' => (string) $session->id,
        ]);
    }

    /** @param array<string, string> $data */
    public function send(string $pushToken, array $data): bool
    {
        $credentials = $this->credentials();
        $accessToken = $credentials ? $this->accessToken($credentials) : null;
        if ($credentials === null || $accessToken === null) {
            return false;
        }

        $projectId = config('services.firebase.project_id') ?: 'trackora-spy';
        $response = Http::withToken($accessToken)
            ->acceptJson()
            ->post("https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send", [
                'message' => [
                    'token' => $pushToken,
                    'data' => $data,
                    'android' => ['priority' => 'HIGH'],
                ],
            ]);

        return $response->successful();
    }

    /** @return array<string, mixed>|null */
    private function credentials(): ?array
    {
        $path = config('services.firebase.credentials');
        if (! $path || ! is_file($path)) {
            return null;
        }
        $json = json_decode((string) file_get_contents($path), true);

        return is_array($json) && isset($json['client_email'], $json['private_key']) ? $json : null;
    }

    /** Returns a cached OAuth access token, or null if it cannot be obtained. */
    private function accessToken(array $credentials): ?string
    {
        return Cache::remember('fcm.access_token', now()->addMinutes(50), function () use ($credentials) {
            $now = time();
            $header = $this->base64Url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
            $claims = $this->base64Url(json_encode([
                'iss' => $credentials['client_email'],
                'scope' => self::SCOPE,
                'aud' => self::TOKEN_URL,
                'iat' => $now,
                'exp' => $now + 3600,
            ]));
            $unsigned = $header.'.'.$claims;

            if (! openssl_sign($unsigned, $signature, $credentials['private_key'], OPENSSL_ALGO_SHA256)) {
                return null;
            }

            $response = Http::asForm()->post(self::TOKEN_URL, [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $unsigned.'.'.$this->base64Url($signature),
            ]);

            return $response->successful() ? $response->json('access_token') : null;
        });
    }

    private function base64Url(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
