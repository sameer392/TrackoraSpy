<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Laravel\Sanctum\HasApiTokens;


class FamilyDevice extends Model
{
    use HasApiTokens, HasFactory;

    /** Computed by the server, so clients never need to compare clocks. */
    protected $appends = ['online'];

    protected $fillable = [
        'user_id',
        'device_name',
        'device_id',
        'status',
        'last_seen_at',
        'push_token',
    ];

    /** The push token is only needed by the server, never shown to clients. */
    protected $hidden = [
        'push_token',
    ];

    protected $casts = [
        'status' => 'string',
        'last_seen_at' => 'datetime',
    ];

    /**
     * Get the user that owns the device.
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    /**
     * Get the camera sessions for this device.
     */
    public function cameraSessions(): HasMany
    {
        return $this->hasMany(CameraSession::class, 'device_id');
    }

    /**
     * A monitored phone checks in about once a minute. Without a check-in for
     * two minutes, it counts as offline. Stopped devices are never online.
     */
    public function getOnlineAttribute(): bool
    {
        return $this->status !== 'inactive'
            && $this->last_seen_at !== null
            && $this->last_seen_at->gt(now()->subMinutes(2));
    }
}
