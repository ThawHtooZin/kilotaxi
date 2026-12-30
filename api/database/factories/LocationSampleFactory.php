<?php

namespace Database\Factories;

use App\Models\ActiveTrip;
use App\Models\LocationSample;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<LocationSample>
 */
class LocationSampleFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'active_trip_id' => ActiveTrip::factory(),
            'sequence' => 1,
            'latitude' => 16.84,
            'longitude' => 96.15,
            'accuracy_m' => 8,
            'recorded_at' => now(),
        ];
    }
}
