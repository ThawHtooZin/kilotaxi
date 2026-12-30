<?php

namespace Database\Seeders;

use App\Models\ChargeEvent;
use Illuminate\Database\Seeder;

class ChargeEventSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        if (! app()->environment(['local', 'testing'])) {
            return;
        }

        ChargeEvent::factory()->create();
    }
}
