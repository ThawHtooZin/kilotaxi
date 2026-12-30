<?php

namespace Database\Factories;

use App\Models\ActiveTrip;
use App\Models\ChargeEvent;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/**
 * @extends Factory<ChargeEvent>
 */
class ChargeEventFactory extends Factory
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
            'event_id' => (string) Str::uuid(),
            'type' => 'one_drop',
            'label' => 'OneDrop',
            'icon' => 'one_drop',
            'amount_mmk' => 500,
            'occurred_at' => now(),
            'latitude' => 16.84,
            'longitude' => 96.15,
            'accuracy_m' => 8,
            'fix_status' => 'valid',
        ];
    }
}
