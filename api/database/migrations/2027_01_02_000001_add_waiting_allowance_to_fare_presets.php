<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->unsignedInteger('waiting_free_minutes')->default(10);
        });
    }

    public function down(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->dropColumn('waiting_free_minutes');
        });
    }
};
