<?php

namespace Database\Seeders;

use App\Models\FarePreset;
use Illuminate\Database\Seeder;

class FarePresetSeeder extends Seeder
{
    public function run(): void
    {
        FarePreset::firstOrCreate(['name' => 'Default'], [
            'base_fare' => 1500, 'included_meters' => 1000, 'per_km' => 700,
            'per_wait_minute' => 100, 'minimum_fare' => 2000, 'waiting_kph' => 5, 'rounding' => 100,
        ]);
    }
}
