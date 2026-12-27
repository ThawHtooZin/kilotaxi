<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class FleetSetting extends Model
{
    use HasFactory;

    protected $fillable = ['hotline', 'default_fare_id', 'commission_mmk', 'minimum_version', 'android_store_url', 'ios_store_url', 'tile_template', 'tile_attribution', 'tile_attribution_url'];
}
