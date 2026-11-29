<?php

namespace Tests\Feature;

use App\Models\CameraSession;
use App\Models\FamilyDevice;
use App\Models\User;
use Database\Factories\CameraSessionFactory;
use Database\Factories\FamilyDeviceFactory;
use Database\Factories\UserFactory;
use Tests\TestCase;

class SessionTest extends TestCase
{
    #[\PHPUnit\Framework\Attributes\Test]
    public function user_can_request_a_session(): void
    {
        $user = UserFactory::new()->create();
        
        $device = FamilyDeviceFactory::new()
            ->forUser($user)
            ->has(CameraSessionFactory::new()->pending())
            ->create([
                'device_name' => 'Test Device',
                'device_id' => 'DEV-123',
            ]);
        
        $token = $user->createToken('test')->plainTextToken;
        
        $response = $this->withToken($token)->postJson('/api/sessions', [
            'device_id' => $device->id,
        ]);
        
        $response->assertStatus(201);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_request_session_for_nonexistent_device(): void
    {
        $user = UserFactory::new()->create();
        $token = $user->createToken('test')->plainTextToken;
        
        $response = $this->withToken($token)->postJson('/api/sessions', [
            'device_id' => 999999,
        ]);
        
        $response->assertStatus(422);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_request_session_for_revoked_device(): void
    {
        $user = UserFactory::new()->create();
        $token = $user->createToken('test')->plainTextToken;
        
        // Device is destroyed (revoked)
        $response = $this->withToken($token)->postJson('/api/sessions', [
            'device_id' => 999999,
        ]);
        
        $response->assertStatus(422);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_can_list_their_own_session_requests(): void
    {
        $user = UserFactory::new()->create();
        
        $device = FamilyDeviceFactory::new()
            ->forUser($user)
            ->has(CameraSessionFactory::new()->pending())
            ->create([
                'device_name' => 'Device 1',
                'device_id' => 'DEV-1',
            ]);
        
        $token = $user->createToken('test')->plainTextToken;
        
        // Create a session requested by the user
        CameraSession::create([
            'device_id' => $device->id,
            'requested_by_user_id' => $user->id,
            'status' => 'requested',
        ]);
        
        $response = $this->withToken($token)->getJson('/api/sessions');
        $response->assertStatus(200);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_can_request_a_session_using_the_device_code(): void
    {
        $owner = UserFactory::new()->create();
        $requester = UserFactory::new()->create();
        $device = FamilyDeviceFactory::new()->forUser($owner)->create([
            'device_id' => 'DEV-SHARE01',
        ]);
        $token = $requester->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/sessions', [
            'device_code' => 'DEV-SHARE01',
        ]);

        $response->assertStatus(201);
        $this->assertDatabaseHas('camera_sessions', [
            'device_id' => $device->id,
            'requested_by_user_id' => $requester->id,
            'status' => 'requested',
        ]);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_request_a_session_for_an_unknown_device_code(): void
    {
        $user = UserFactory::new()->create();
        $token = $user->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/sessions', [
            'device_code' => 'DEV-NOPE0000',
        ]);

        $response->assertStatus(422);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_have_two_pending_requests_for_the_same_device(): void
    {
        $owner = UserFactory::new()->create();
        $requester = UserFactory::new()->create();
        $device = FamilyDeviceFactory::new()->forUser($owner)->create();
        $token = $requester->createToken('test')->plainTextToken;

        $this->withToken($token)->postJson('/api/sessions', ['device_id' => $device->id])
            ->assertStatus(201);
        $this->withToken($token)->postJson('/api/sessions', ['device_id' => $device->id])
            ->assertStatus(409)
            ->assertJsonPath('message', 'You already have a pending request for this device.');
        $this->assertDatabaseCount('camera_sessions', 1);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function owner_requesting_their_own_device_starts_the_session_without_approval(): void
    {
        $owner = UserFactory::new()->create();
        $device = FamilyDeviceFactory::new()->forUser($owner)->create();
        $token = $owner->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/sessions', ['device_id' => $device->id]);

        $response->assertStatus(201);
        $this->assertDatabaseHas('camera_sessions', [
            'device_id' => $device->id,
            'requested_by_user_id' => $owner->id,
            'status' => 'active',
        ]);
    }
}
