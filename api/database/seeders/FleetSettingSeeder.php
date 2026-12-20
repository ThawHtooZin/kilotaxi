<?php

namespace Database\Seeders;

use App\Models\FarePreset;
use App\Models\FleetSetting;
use Illuminate\Database\Seeder;

class FleetSettingSeeder extends Seeder
{
    public function run(): void
    {
        $fare = FarePreset::firstOrFail();
        FleetSetting::firstOrCreate(['id' => 1], ['default_fare_id' => $fare->id]);
    }
}
