<?php

namespace Database\Seeders;

use App\Models\Driver;
use App\Models\Trip;
use Illuminate\Database\Seeder;

class TripSeeder extends Seeder
{
    public function run(): void
    {
        Driver::query()->each(function (Driver $driver) {
            Trip::factory()->count(5)->create(['driver_id' => $driver->id]);
        });
    }
}
