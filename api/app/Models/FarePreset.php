<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class FarePreset extends Model
{
    use HasFactory;

    protected $fillable = [
        'name', 'base_fare', 'included_meters', 'per_km', 'per_wait_minute',
        'minimum_fare', 'waiting_kph', 'rounding', 'waiting_block_minutes', 'waiting_block_amount', 'area',
    ];
}
