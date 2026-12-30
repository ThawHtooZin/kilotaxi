<?php

namespace Database\Seeders;

use App\Models\LocationSample;
use Illuminate\Database\Seeder;

class LocationSampleSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        if (! app()->environment(['local', 'testing'])) {
            return;
        }

        LocationSample::factory()->create();
    }
}
