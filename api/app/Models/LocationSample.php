<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class LocationSample extends Model
{
    use HasFactory;

    protected $guarded = [];

    protected function casts(): array
    {
        return ['sequence' => 'integer', 'latitude' => 'float', 'longitude' => 'float', 'accuracy_m' => 'float', 'recorded_at' => 'datetime'];
    }
}
