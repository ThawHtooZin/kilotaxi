<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ActiveTrip extends Model
{
    use HasFactory;

    protected $guarded = [];

    protected function casts(): array
    {
        return ['fare_snapshot' => 'array', 'authorized_charges' => 'array', 'charge_icons' => 'array', 'started_at' => 'datetime', 'ended_at' => 'datetime', 'last_received_at' => 'datetime'];
    }

    public function driver(): BelongsTo
    {
        return $this->belongsTo(Driver::class)->withTrashed();
    }

    public function trip(): BelongsTo
    {
        return $this->belongsTo(Trip::class);
    }

    public function samples(): HasMany
    {
        return $this->hasMany(LocationSample::class);
    }

    public function charges(): HasMany
    {
        return $this->hasMany(ChargeEvent::class);
    }
}
