<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class FleetSetting extends Model
{
    use HasFactory;

    protected $fillable = ['hotline', 'default_fare_id'];
}
