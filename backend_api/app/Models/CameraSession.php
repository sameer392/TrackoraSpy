<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;


class CameraSession extends Model
{
    use HasFactory;

    protected $fillable = [
        'device_id',
        'requested_by_user_id',
        'status',
        'started_at',
        'ended_at',
    ];

    protected $casts = [
        'status' => 'string',
        'started_at' => 'datetime',
        'ended_at' => 'datetime',
    ];

    /**
     * Get the device for this session.
     */
    public function device(): BelongsTo
    {
        return $this->belongsTo(FamilyDevice::class, 'device_id');
    }

    /**
     * Get the user who requested this session.
     */
    public function requester(): BelongsTo
    {
        return $this->belongsTo(User::class, 'requested_by_user_id');
    }
}
