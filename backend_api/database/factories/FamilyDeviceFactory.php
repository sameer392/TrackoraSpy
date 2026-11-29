<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<\App\Models\FamilyDevice>
 */
class FamilyDeviceFactory extends Factory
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
            'user_id' => User::factory(),
            'device_name' => fake()->words(3, true),
            'device_id' => strtoupper(fake()->unique()->bothify('DEV-???????')),
            'status' => 'active',
            'last_seen_at' => now(),
        ];
    }

    /**
     * Indicate that the device belongs to a specific user.
     */
    public function forUser(User $user): static
    {
        return $this->state(fn (array $attributes) => [
            'user_id' => $user->id,
        ]);
    }

    /**
     * Indicate that the device is inactive.
     */
    public function inactive(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => 'inactive',
            'last_seen_at' => now()->subDays(7),
        ]);
    }

    /**
     * Indicate that the device was just seen.
     */
    public function recentlySeen(): static
    {
        return $this->state(fn (array $attributes) => [
            'last_seen_at' => now()->subMinutes(5),
        ]);
    }
}