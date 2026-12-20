<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('drivers', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('phone', 40)->nullable();
            $table->string('vehicle_model');
            $table->string('registration', 40)->unique();
            $table->boolean('enabled')->default(true);
            $table->timestamps();
        });

        Schema::create('fare_presets', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->unsignedInteger('base_fare');
            $table->unsignedInteger('included_meters');
            $table->unsignedInteger('per_km');
            $table->unsignedInteger('per_wait_minute');
            $table->unsignedInteger('minimum_fare');
            $table->unsignedInteger('waiting_kph');
            $table->unsignedInteger('rounding');
            $table->timestamps();
        });

        Schema::create('fleet_settings', function (Blueprint $table) {
            $table->id();
            $table->string('hotline', 40)->nullable();
            $table->foreignId('default_fare_id')->nullable()->constrained('fare_presets')->nullOnDelete();
            $table->timestamps();
        });

        Schema::create('trips', function (Blueprint $table) {
            $table->id();
            $table->foreignId('driver_id')->constrained()->restrictOnDelete();
            $table->uuid('client_id');
            $table->timestamp('started_at');
            $table->timestamp('ended_at')->index();
            $table->unsignedBigInteger('distance_m');
            $table->unsignedInteger('active_seconds');
            $table->unsignedInteger('waiting_seconds');
            $table->unsignedBigInteger('total_mmk');
            $table->json('breakdown');
            $table->json('extras');
            $table->json('fare_snapshot');
            $table->timestamps();
            $table->unique(['driver_id', 'client_id']);
        });

        $now = now();
        $fareId = DB::table('fare_presets')->insertGetId([
            'name' => 'Default',
            'base_fare' => 1500,
            'included_meters' => 1000,
            'per_km' => 700,
            'per_wait_minute' => 100,
            'minimum_fare' => 2000,
            'waiting_kph' => 5,
            'rounding' => 100,
            'created_at' => $now,
            'updated_at' => $now,
        ]);
        DB::table('fleet_settings')->insert([
            'id' => 1, 'hotline' => null, 'default_fare_id' => $fareId,
            'created_at' => $now, 'updated_at' => $now,
        ]);
    }

    public function down(): void
    {
        Schema::dropIfExists('trips');
        Schema::dropIfExists('fleet_settings');
        Schema::dropIfExists('fare_presets');
        Schema::dropIfExists('drivers');
    }
};
