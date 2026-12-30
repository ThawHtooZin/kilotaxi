<?php

namespace Database\Seeders;

use App\Models\ActiveTrip;
use Illuminate\Database\Seeder;

class ActiveTripSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        if (! app()->environment(['local', 'testing'])) {
            return;
        }

        ActiveTrip::factory()->create();
    }
}
