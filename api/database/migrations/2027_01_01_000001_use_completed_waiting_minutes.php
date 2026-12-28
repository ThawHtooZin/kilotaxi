<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->unsignedInteger('waiting_per_minute')->default(200);
        });
        DB::table('fare_presets')->orderBy('id')->each(function ($fare) {
            $minutes = max(1, (int) $fare->waiting_block_minutes);
            DB::table('fare_presets')->where('id', $fare->id)->update([
                'waiting_per_minute' => (int) round($fare->waiting_block_amount / $minutes),
                'rounding' => 50,
            ]);
        });
    }

    public function down(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->dropColumn('waiting_per_minute');
        });
    }
};
