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

    protected $fillable = [
        'user_id',
        'device_name',
        'device_id',
        'status',
        'last_seen_at',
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
}
