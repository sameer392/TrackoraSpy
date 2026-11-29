<?php

namespace Tests\Feature;

use App\Models\FamilyDevice;
use App\Models\User;
use Database\Factories\FamilyDeviceFactory;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class DeviceTest extends TestCase
{
    use RefreshDatabase;

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_can_enroll_a_device()
    {
        $user = User::factory()->create();
        $token = $user->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/devices', [
            'device_name' => 'Test Device',
            'device_id' => 'DEV-123',
            'status' => 'active',
        ]);

        $response->assertStatus(201);
        $this->assertDatabaseHas('family_devices', [
            'device_name' => 'Test Device',
            'device_id' => 'DEV-123',
            'user_id' => $user->id,
        ]);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_can_list_their_own_devices()
    {
        $user = User::factory()->create();
        $familyDevice = FamilyDeviceFactory::new()->create([
            'device_name' => 'Device 1',
            'device_id' => 'DEV-1',
            'status' => 'active',
            'user_id' => $user->id,
        ]);
        $token = $user->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->getJson('/api/devices');

        $response->assertStatus(200);
        $response->assertJsonCount(1, 'data');
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_enroll_device_with_missing_name()
    {
        $user = User::factory()->create();
        $token = $user->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/devices', [
            'device_id' => 'DEV-456',
            // missing device_name
        ]);

        $response->assertStatus(422);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_access_another_users_device_details()
    {
        $user1 = User::factory()->create();
        $user2 = User::factory()->create();
        
        $familyDevice = FamilyDeviceFactory::new()->create([
            'device_name' => 'User 1 Device',
            'device_id' => 'DEV-U1',
            'status' => 'active',
            'user_id' => $user1->id,
        ]);

        $token = $user2->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->getJson("/api/devices/{$familyDevice->id}");

        $response->assertStatus(403);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_cannot_revoke_another_users_device()
    {
        $user1 = User::factory()->create();
        $user2 = User::factory()->create();
        
        $familyDevice = FamilyDeviceFactory::new()->create([
            'device_name' => 'User 1 Device',
            'device_id' => 'DEV-U1',
            'status' => 'active',
            'user_id' => $user1->id,
        ]);

        $token = $user2->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->deleteJson("/api/devices/{$familyDevice->id}");

        $response->assertStatus(403);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function user_can_revoke_their_own_device()
    {
        $user = User::factory()->create();
        $familyDevice = FamilyDeviceFactory::new()->create([
            'device_name' => 'My Device',
            'device_id' => 'DEV-MY',
            'status' => 'active',
            'user_id' => $user->id,
        ]);
        $token = $user->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->deleteJson("/api/devices/{$familyDevice->id}");

        $response->assertStatus(200);
        $this->assertDatabaseMissing('family_devices', ['id' => $familyDevice->id]);
    }
}
