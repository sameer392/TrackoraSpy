<?php

namespace App\Policies;

use App\Models\CameraSession;
use App\Models\User;

class CameraSessionPolicy
{
    /**
     * Determine whether the user can view the session request.
     */
    public function view(User $user, CameraSession $session): bool
    {
        // Anyone who is the requester or the owner of the device can view it.
        // Since we are checking ownership via the device relation.
        return $user->id === $session->requested_by_user_id || $session->device->user_id === $user->id;
    }

    /**
     * Determine whether the user can accept the session request.
     */
    public function accept(User $user, CameraSession $session): bool
    {
        return $session->device->user_id === $user->id;
    }

    /**
     * Determine whether the user can deny the session request.
     */
    public function deny(User $user, CameraSession $session): bool
    {
        return $session->device->user_id === $user->id;
    }

    /**
     * Determine whether the user can end the session.
     */
    public function end(User $user, CameraSession $session): bool
    {
        // Both requester and owner can end an active session.
        return $user->id === $session->requested_by_user_id || $session->device->user_id === $user->id;
    }

    /**
     * Determine whether the user can cancel the session request.
     */
    public function cancel(User $user, CameraSession $session): bool
    {
        return $user->id === $session->requested_by_user_id;
    }
}
