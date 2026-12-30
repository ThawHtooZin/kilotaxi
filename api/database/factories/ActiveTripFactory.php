<?php

namespace Database\Factories;

use App\Models\ActiveTrip;
use App\Models\Driver;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/**
 * @extends Factory<ActiveTrip>
 */
class ActiveTripFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'driver_id' => Driver::factory(),
            'client_id' => (string) Str::uuid(),
            'status' => 'active',
            'fare_snapshot' => ['name' => 'Example', 'one_drop_mmk' => 500],
            'authorized_charges' => [['label' => 'OneDrop', 'amount' => 500]],
            'charge_icons' => [],
            'started_at' => now(),
            'last_received_at' => now(),
        ];
    }
}
