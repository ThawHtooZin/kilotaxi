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
            'per_km' => 700,
            'per_wait_minute' => 0,
            'minimum_fare' => null,
            'waiting_kph' => 5,
            'waiting_block_minutes' => 5,
            'waiting_block_amount' => 1000,
            'waiting_per_minute' => 200,
            'waiting_free_minutes' => 10,
            'rounding' => 50,
        ];
    }
}
