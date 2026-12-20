<?php

namespace Database\Factories;

use App\Models\Driver;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Driver> */
class DriverFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => fake()->name(),
            'phone' => fake()->numerify('+959#########'),
            'vehicle_model' => fake()->randomElement(['Toyota Vitz', 'Toyota Belta', 'Honda Fit']),
            'registration' => strtoupper(fake()->unique()->bothify('YGN-####')),
            'enabled' => true,
        ];
    }
}
