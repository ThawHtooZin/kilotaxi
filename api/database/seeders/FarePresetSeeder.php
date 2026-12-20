<?php

namespace Database\Seeders;

use App\Models\FarePreset;
use Illuminate\Database\Seeder;

class FarePresetSeeder extends Seeder
{
    public function run(): void
    {
        FarePreset::firstOrCreate(['name' => 'Default'], [
            'base_fare' => 1500, 'included_meters' => 0, 'per_km' => 700,
            'per_wait_minute' => 0, 'minimum_fare' => null, 'waiting_kph' => 5, 'rounding' => 1,
            'waiting_block_minutes' => 5, 'waiting_block_amount' => 1000,
        ]);
    }
}
