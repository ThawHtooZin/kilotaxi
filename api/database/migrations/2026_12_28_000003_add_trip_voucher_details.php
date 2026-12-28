<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('trips', function (Blueprint $table) {
            $table->double('max_speed_kph')->nullable();
            $table->string('start_locality', 160)->nullable();
            $table->string('end_locality', 160)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('trips', function (Blueprint $table) {
            $table->dropColumn(['max_speed_kph', 'start_locality', 'end_locality']);
        });
    }
};
