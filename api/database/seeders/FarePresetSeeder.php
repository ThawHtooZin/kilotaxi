<?php

namespace Database\Seeders;

use App\Models\FarePreset;
use Illuminate\Database\Seeder;

class FarePresetSeeder extends Seeder
{
    public function run(): void
    {
        FarePreset::firstOrCreate(['name' => 'Default'], [
            'base_fare' => 1500, 'per_km' => 700,
            'per_wait_minute' => 0, 'minimum_fare' => null, 'waiting_kph' => 5, 'rounding' => 50,
            'waiting_per_minute' => 200,
            'waiting_free_minutes' => 10,
        ]);
    }
}
