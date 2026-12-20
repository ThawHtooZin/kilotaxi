<?php

namespace Database\Factories;

use App\Models\FarePreset;
use App\Models\FleetSetting;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<FleetSetting> */
class FleetSettingFactory extends Factory
{
    public function definition(): array
    {
        return ['hotline' => null, 'default_fare_id' => FarePreset::factory()];
    }
}
