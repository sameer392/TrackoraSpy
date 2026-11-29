<?php

namespace Tests\Feature;

use App\Models\CameraSession;
use App\Models\FamilyDevice;
use App\Services\FcmSender;
use Database\Factories\CameraSessionFactory;
use Database\Factories\FamilyDeviceFactory;
use Database\Factories\UserFactory;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class FcmSenderTest extends TestCase
{
    use RefreshDatabase;

    /** Writes a throwaway service-account file and points the config at it. */
    private function fakeCredentials(): void
    {
        $key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
        openssl_pkey_export($key, $privateKey);
        $path = sys_get_temp_dir().'/fcm-test-'.uniqid().'.json';
        file_put_contents($path, json_encode([
            'type' => 'service_account',
            'project_id' => 'trackora-spy',
            'client_email' => 'test@trackora-spy.iam.gserviceaccount.com',
            'private_key' => $privateKey,
        ]));
        config(['services.firebase.credentials' => $path]);
    }

    private function liveSession(?string $pushToken): CameraSession
    {
        $owner = UserFactory::new()->create();
        $device = FamilyDeviceFactory::new()->forUser($owner)->create(['push_token' => $pushToken]);

        return CameraSessionFactory::new()->active()->create([
            'device_id' => $device->id,
            'requested_by_user_id' => $owner->id,
        ]);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function nothing_is_sent_when_the_device_has_no_push_token(): void
    {
        Http::fake();
        $this->fakeCredentials();
        $session = $this->liveSession(null);

        $sent = app(FcmSender::class)->notifyLiveView($session->device, $session);

        $this->assertFalse($sent);
        Http::assertNothingSent();
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function a_high_priority_live_view_message_is_sent_to_the_device(): void
    {
        Http::fake([
            'oauth2.googleapis.com/*' => Http::response(['access_token' => 'test-access'], 200),
            'fcm.googleapis.com/*' => Http::response(['name' => 'projects/trackora-spy/messages/1'], 200),
        ]);
        $this->fakeCredentials();
        $session = $this->liveSession('phone-push-token');

        $sent = app(FcmSender::class)->notifyLiveView($session->device, $session);

        $this->assertTrue($sent);
        Http::assertSent(function ($request) use ($session) {
            return str_contains($request->url(), 'projects/trackora-spy/messages')
                && $request->header("Authorization")[0] === "Bearer test-access"
                && $request->data()["message"]["token"] === "phone-push-token"
                && $request->data()["message"]["android"]["priority"] === "HIGH"
                && $request->data()["message"]["data"]["type"] === "live_view"
                && $request->data()["message"]["data"]["session_id"] === (string) $session->id;
        });
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function nothing_is_sent_when_credentials_are_not_configured(): void
    {
        Http::fake();
        config(['services.firebase.credentials' => null]);
        $session = $this->liveSession('phone-push-token');

        $this->assertFalse(app(FcmSender::class)->notifyLiveView($session->device, $session));
        Http::assertNothingSent();
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function the_monitored_phone_can_register_its_push_token(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->withToken($owner->createToken('t')->plainTextToken)
            ->postJson('/api/pairing-codes')->json('data.code');
        $deviceToken = $this->postJson('/api/devices/register', [
            'pairing_code' => $code,
            'device_name' => 'Kids Tablet',
        ])->json('token');

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)
            ->postJson('/api/devices/push-token', ['push_token' => 'phone-push-token'])
            ->assertStatus(200);

        $this->assertSame('phone-push-token', FamilyDevice::first()->push_token);
    }
}
