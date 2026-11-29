<?php

namespace App\Policies;

use App\Models\FamilyDevice;
use App\Models\User;

class FamilyDevicePolicy
{
    /**
     * Determine whether the user can view the device.
     */
    public function view(User $user, FamilyDevice $device): bool
    {
        return $user->id === $device->user_id;
    }

    /**
     * Determine whether the user can delete the device.
     */
    public function delete(User $user, FamilyDevice $device): bool
    {
        return $user->id === $device->user_id;
    }
}
