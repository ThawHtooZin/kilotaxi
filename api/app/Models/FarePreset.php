<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class FarePreset extends Model
{
    use HasFactory;

    protected $fillable = [
        'name', 'one_drop_mmk', 'base_fare', 'per_km', 'per_wait_minute',
        'minimum_fare', 'waiting_kph', 'rounding', 'waiting_block_minutes', 'waiting_block_amount', 'waiting_per_minute', 'waiting_free_minutes', 'area',
    ];

    protected $hidden = ['per_wait_minute', 'minimum_fare', 'waiting_kph', 'waiting_block_minutes', 'waiting_block_amount', 'rounding'];
}
