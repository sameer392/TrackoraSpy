<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * One WebRTC signaling message (offer, answer, or ICE candidate) for a
 * camera session. The server only relays these; it never sees video.
 */
class SessionSignal extends Model
{
    protected $fillable = [
        'camera_session_id',
        'from_role',
        'type',
        'payload',
    ];

    public function session(): BelongsTo
    {
        return $this->belongsTo(CameraSession::class, 'camera_session_id');
    }
}
