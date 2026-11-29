<?php

namespace Tests\Feature;

use Database\Factories\CameraSessionFactory;
use Database\Factories\FamilyDeviceFactory;
use Database\Factories\UserFactory;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SignalTest extends TestCase
{
    use RefreshDatabase;

    /** Returns [owner, viewer, device, deviceToken, session]. */
    private function activeSession(): array
    {
        $owner = UserFactory::new()->create();
        $viewer = UserFactory::new()->create();
        $device = FamilyDeviceFactory::new()->forUser($owner)->create();
        $deviceToken = $device->createToken('device', ['device'])->plainTextToken;
        $session = CameraSessionFactory::new()->active()->create([
            'device_id' => $device->id,
            'requested_by_user_id' => $viewer->id,
        ]);

        return [$owner, $viewer, $device, $deviceToken, $session];
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function viewer_and_device_exchange_offer_and_answer(): void
    {
        [, $viewer, , $deviceToken, $session] = $this->activeSession();
        $viewerToken = $viewer->createToken('test')->plainTextToken;

        $this->withToken($viewerToken)->postJson("/api/sessions/{$session->id}/signals", [
            'type' => 'offer', 'payload' => 'v=0 offer-sdp',
        ])->assertStatus(201);

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->getJson("/api/sessions/{$session->id}/signals?after=0")
            ->assertStatus(200)
            ->assertJsonPath('data.0.type', 'offer')
            ->assertJsonPath('data.0.payload', 'v=0 offer-sdp');

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->postJson("/api/sessions/{$session->id}/signals", [
            'type' => 'answer', 'payload' => 'v=0 answer-sdp',
        ])->assertStatus(201);

        $this->app['auth']->forgetGuards();
        $this->withToken($viewerToken)->getJson("/api/sessions/{$session->id}/signals?after=0")
            ->assertStatus(200)
            ->assertJsonPath('data.0.type', 'answer');
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function a_viewer_only_sees_messages_from_the_device(): void
    {
        [, $viewer, , $deviceToken, $session] = $this->activeSession();
        $viewerToken = $viewer->createToken('test')->plainTextToken;

        $this->withToken($viewerToken)->postJson("/api/sessions/{$session->id}/signals", [
            'type' => 'candidate', 'payload' => 'own-candidate',
        ])->assertStatus(201);

        $this->app['auth']->forgetGuards();
        $this->withToken($viewerToken)->getJson("/api/sessions/{$session->id}/signals?after=0")
            ->assertStatus(200)
            ->assertJsonCount(0, 'data');
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function other_accounts_cannot_signal_or_read(): void
    {
        [, , , , $session] = $this->activeSession();
        $stranger = UserFactory::new()->create();
        $token = $stranger->createToken('test')->plainTextToken;

        $this->withToken($token)->postJson("/api/sessions/{$session->id}/signals", [
            'type' => 'offer', 'payload' => 'x',
        ])->assertStatus(403);
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson("/api/sessions/{$session->id}/signals")
            ->assertStatus(403);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function signals_are_refused_for_sessions_that_are_not_active(): void
    {
        [, $viewer, $device, , ] = $this->activeSession();
        $requested = CameraSessionFactory::new()->create([
            'device_id' => $device->id,
            'requested_by_user_id' => $viewer->id,
            'status' => 'requested',
        ]);
        $viewerToken = $viewer->createToken('test')->plainTextToken;

        $this->withToken($viewerToken)->postJson("/api/sessions/{$requested->id}/signals", [
            'type' => 'offer', 'payload' => 'x',
        ])->assertStatus(400);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function device_lists_its_active_sessions(): void
    {
        [, , , $deviceToken, $session] = $this->activeSession();

        $this->withToken($deviceToken)->getJson('/api/devices/active-sessions')
            ->assertStatus(200)
            ->assertJsonPath('data.0.id', $session->id);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function account_token_cannot_read_device_active_sessions(): void
    {
        [$owner] = $this->activeSession();
        $token = $owner->createToken('test')->plainTextToken;

        $this->withToken($token)->getJson('/api/devices/active-sessions')
            ->assertStatus(403);
    }
}
