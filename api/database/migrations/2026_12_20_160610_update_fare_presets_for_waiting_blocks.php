<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->unsignedInteger('minimum_fare')->nullable()->change();
            $table->unsignedInteger('waiting_block_minutes')->default(5);
            $table->unsignedInteger('waiting_block_amount')->default(1000);
        });

        DB::table('fare_presets')->where([
            'name' => 'Default',
            'base_fare' => 1500,
            'included_meters' => 1000,
            'per_km' => 700,
            'per_wait_minute' => 100,
            'minimum_fare' => 2000,
            'rounding' => 100,
        ])->update(['included_meters' => 0, 'rounding' => 1]);

        DB::table('fare_presets')->update(['minimum_fare' => null]);
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        DB::table('fare_presets')->whereNull('minimum_fare')->update(['minimum_fare' => 0]);

        Schema::table('fare_presets', function (Blueprint $table) {
            $table->unsignedInteger('minimum_fare')->nullable(false)->change();
            $table->dropColumn(['waiting_block_minutes', 'waiting_block_amount']);
        });
    }
};
