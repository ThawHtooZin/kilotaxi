<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\SoftDeletes;

class Trip extends Model
{
    use HasFactory, SoftDeletes;

    public function toArray(): array
    {
        $data = parent::toArray();
        if (isset($data['fare_snapshot']) && is_array($data['fare_snapshot'])) {
            unset($data['fare_snapshot']['included_meters']);
        }

        return $data;
    }

    protected $hidden = ['route_points', 'submitted_route_hash', 'deleted_at'];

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
