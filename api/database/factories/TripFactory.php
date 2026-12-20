<?php

namespace Database\Factories;

use App\Models\Driver;
use App\Models\Trip;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<Trip> */
class TripFactory extends Factory
{
    public function definition(): array
    {
        $ended = now()->subMinutes(fake()->numberBetween(1, 1440));

        return [
            'driver_id' => Driver::factory(),
            'client_id' => (string) Str::uuid(),
            'started_at' => $ended->copy()->subMinutes(20),
            'ended_at' => $ended,
            'distance_m' => 5000,
            'active_seconds' => 1200,
            'waiting_seconds' => 0,
            'total_mmk' => 4300,
            'breakdown' => ['base_mmk' => 1500, 'distance_mmk' => 2800, 'waiting_mmk' => 0, 'extras_mmk' => 0, 'adjustment_mmk' => 0],
            'extras' => [],
            'fare_snapshot' => ['name' => 'Default', 'base_fare' => 1500, 'included_meters' => 1000, 'per_km' => 700, 'per_wait_minute' => 100, 'minimum_fare' => 2000, 'waiting_kph' => 5, 'rounding' => 100],
        ];
    }
}
