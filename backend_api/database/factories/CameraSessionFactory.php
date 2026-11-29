<?php

namespace Database\Factories;

use App\Models\FamilyDevice;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<\App\Models\CameraSession>
 */
class CameraSessionFactory extends Factory
{
    /**
     * The current password being used by the factory.
     */
    protected static ?string $password;

    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'device_id' => FamilyDevice::factory(),
            'requested_by_user_id' => User::factory()->create(['password' => static::$password ??= \Illuminate\Support\Facades\Hash::make('password')])->id,
            'status' => 'requested',
            'started_at' => null,
            'ended_at' => null,
        ];
    }

    /**
     * Indicate that the session has not been requested yet.
     */
    public function pending(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => 'requested',
            'started_at' => null,
            'ended_at' => null,
        ]);
    }

    /**
     * Indicate that the session is active.
     */
    public function active(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => 'active',
            'started_at' => now(),
            'ended_at' => null,
        ]);
    }

    /**
     * Indicate that the session was denied.
     */
    public function denied(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => 'denied',
            'started_at' => null,
            'ended_at' => now(),
        ]);
    }

    /**
     * Indicate that the session has ended.
     */
    public function ended(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => 'ended',
            'started_at' => now()->subHours(1),
            'ended_at' => now(),
        ]);
    }
}