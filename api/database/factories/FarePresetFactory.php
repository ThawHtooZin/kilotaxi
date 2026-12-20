<?php

namespace Database\Factories;

use App\Models\FarePreset;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<FarePreset> */
class FarePresetFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => fake()->unique()->words(2, true),
            'base_fare' => 1500,
            'included_meters' => 1000,
            'per_km' => 700,
            'per_wait_minute' => 100,
            'minimum_fare' => 2000,
            'waiting_kph' => 5,
            'rounding' => 100,
        ];
    }
}
