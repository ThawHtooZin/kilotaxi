<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class ChargeEvent extends Model
{
    use HasFactory;

    protected $guarded = [];

    protected function casts(): array
    {
        return ['amount_mmk' => 'integer', 'latitude' => 'float', 'longitude' => 'float', 'accuracy_m' => 'float', 'occurred_at' => 'datetime'];
    }
}
