<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Trip extends Model
{
    use HasFactory;

    protected $hidden = ['route_points'];

    protected $fillable = [
        'driver_id', 'client_id', 'started_at', 'ended_at', 'distance_m',
        'active_seconds', 'waiting_seconds', 'total_mmk', 'breakdown', 'extras', 'fare_snapshot', 'route_points', 'status',
        'max_speed_kph', 'start_locality', 'end_locality',
    ];

    protected function casts(): array
    {
        return [
            'started_at' => 'datetime',
            'ended_at' => 'datetime',
            'distance_m' => 'integer',
            'active_seconds' => 'integer',
            'waiting_seconds' => 'integer',
            'total_mmk' => 'integer',
            'max_speed_kph' => 'float',
            'breakdown' => 'array',
            'extras' => 'array',
            'fare_snapshot' => 'array',
            'route_points' => 'array',
        ];
    }

    public function driver(): BelongsTo
    {
        return $this->belongsTo(Driver::class)->withTrashed();
    }
}
