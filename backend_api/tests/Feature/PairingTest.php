<?php

namespace Tests\Feature;

use App\Models\FamilyDevice;
use App\Models\PairingCode;
use App\Models\User;
use Database\Factories\UserFactory;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PairingTest extends TestCase
{
    use RefreshDatabase;

    /** Creates a pairing code through the API and returns the displayed code. */
    private function createPairingCode(User $owner): string
    {
        $token = $owner->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->postJson('/api/pairing-codes');
        $response->assertStatus(201);

        return $response->json('data.code');
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function owner_gets_a_displayed_pairing_code(): void
    {
        $owner = UserFactory::new()->create();

        $code = $this->createPairingCode($owner);

        $this->assertMatchesRegularExpression('/^[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$/', $code);
        $this->assertDatabaseCount('device_pairing_codes', 1);
        $this->assertDatabaseMissing('device_pairing_codes', ['code_hash' => $code]);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function device_registers_with_a_valid_code_and_gets_its_own_token(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);

        $response = $this->postJson('/api/devices/register', [
            'pairing_code' => strtolower($code),
            'device_name' => 'Kids Tablet',
        ]);

        $response->assertStatus(201);
        $response->assertJsonPath('device.device_name', 'Kids Tablet');
        $this->assertNotEmpty($response->json('token'));
        $this->assertDatabaseHas('family_devices', [
            'user_id' => $owner->id,
            'device_name' => 'Kids Tablet',
            'status' => 'active',
        ]);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function a_pairing_code_works_only_once(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);

        $this->postJson('/api/devices/register', ['pairing_code' => $code, 'device_name' => 'First'])
            ->assertStatus(201);

        $this->postJson('/api/devices/register', ['pairing_code' => $code, 'device_name' => 'Second'])
            ->assertStatus(422);
        $this->assertSame(1, FamilyDevice::count());
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function an_expired_pairing_code_is_refused(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);
        PairingCode::query()->update(['expires_at' => now()->subMinute()]);

        $this->postJson('/api/devices/register', ['pairing_code' => $code, 'device_name' => 'Late'])
            ->assertStatus(422);
        $this->assertSame(0, FamilyDevice::count());
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function an_unknown_pairing_code_is_refused(): void
    {
        $this->postJson('/api/devices/register', ['pairing_code' => 'ZZZZ-ZZZZ', 'device_name' => 'Nope'])
            ->assertStatus(422);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function device_token_cannot_use_account_endpoints(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);
        $deviceToken = $this->postJson('/api/devices/register', [
            'pairing_code' => $code,
            'device_name' => 'Kids Tablet',
        ])->json('token');

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->getJson('/api/devices')->assertStatus(403);
        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->getJson('/api/sessions')->assertStatus(403);
        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->postJson('/api/pairing-codes')->assertStatus(403);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function device_heartbeat_updates_last_seen(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);
        $deviceToken = $this->postJson('/api/devices/register', [
            'pairing_code' => $code,
            'device_name' => 'Kids Tablet',
        ])->json('token');
        FamilyDevice::query()->update(['last_seen_at' => now()->subDay()]);

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->postJson('/api/devices/heartbeat')->assertStatus(200);

        $this->assertTrue(FamilyDevice::first()->last_seen_at->isToday());
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function account_token_cannot_send_device_heartbeat(): void
    {
        $owner = UserFactory::new()->create();
        $token = $owner->createToken('test')->plainTextToken;

        $this->withToken($token)->postJson('/api/devices/heartbeat')->assertStatus(403);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function unregister_marks_the_device_inactive_and_revokes_its_token(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);
        $deviceToken = $this->postJson('/api/devices/register', [
            'pairing_code' => $code,
            'device_name' => 'Kids Tablet',
        ])->json('token');

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->postJson('/api/devices/unregister')->assertStatus(200);

        $this->assertSame('inactive', FamilyDevice::first()->status);
        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->postJson('/api/devices/heartbeat')->assertStatus(401);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function device_reports_online_from_its_last_check_in(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);
        $deviceToken = $this->postJson('/api/devices/register', [
            'pairing_code' => $code,
            'device_name' => 'Kids Tablet',
        ])->json('token');
        $ownerToken = $owner->createToken('test')->plainTextToken;

        $this->app['auth']->forgetGuards();
        $this->withToken($ownerToken)->getJson('/api/devices')->assertJsonPath('data.0.online', true);

        FamilyDevice::query()->update(['last_seen_at' => now()->subMinutes(5)]);
        $this->app['auth']->forgetGuards();
        $this->withToken($ownerToken)->getJson('/api/devices')->assertJsonPath('data.0.online', false);
    }

    #[\PHPUnit\Framework\Attributes\Test]
    public function unregister_ends_open_live_view_sessions(): void
    {
        $owner = UserFactory::new()->create();
        $code = $this->createPairingCode($owner);
        $deviceToken = $this->postJson('/api/devices/register', [
            'pairing_code' => $code,
            'device_name' => 'Kids Tablet',
        ])->json('token');
        $device = FamilyDevice::first();
        $session = \Database\Factories\CameraSessionFactory::new()->active()->create([
            'device_id' => $device->id,
            'requested_by_user_id' => $owner->id,
        ]);

        $this->app['auth']->forgetGuards();
        $this->withToken($deviceToken)->postJson('/api/devices/unregister')->assertStatus(200);

        $this->assertSame('ended', $session->fresh()->status);
    }
}
