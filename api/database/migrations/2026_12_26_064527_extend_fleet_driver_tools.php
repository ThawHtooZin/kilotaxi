<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->string('area', 20)->default('city');
        });
        $defaultFareId = DB::table('fleet_settings')->where('id', 1)->value('default_fare_id');
        $defaultFare = DB::table('fare_presets')->where('id', $defaultFareId)->first()
            ?? DB::table('fare_presets')->orderBy('id')->first();
        $existingOutside = DB::table('fare_presets')->where('name', 'Outside city')->first();
        if ($existingOutside) {
            DB::table('fare_presets')->where('id', $existingOutside->id)->update(['area' => 'outside']);
        } elseif ($defaultFare) {
            $rates = (array) $defaultFare;
            unset($rates['id']);
            DB::table('fare_presets')->insert([...$rates, 'name' => 'Outside city', 'area' => 'outside',
                'created_at' => now(), 'updated_at' => now()]);
        }
        Schema::table('extra_charge_presets', function (Blueprint $table) {
            $table->string('icon', 30)->default('plus');
        });
        Schema::table('trips', function (Blueprint $table) {
            $table->string('status', 20)->default('completed')->index();
        });
        Schema::table('fleet_settings', function (Blueprint $table) {
            $table->unsignedInteger('commission_mmk')->default(0);
            $table->string('minimum_version', 30)->nullable();
            $table->text('android_store_url')->nullable();
            $table->text('ios_store_url')->nullable();
            $table->text('tile_template')->nullable();
            $table->string('tile_attribution', 200)->nullable();
            $table->text('tile_attribution_url')->nullable();
        });
        Schema::create('wallet_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('driver_id')->constrained()->restrictOnDelete();
            $table->foreignId('trip_id')->nullable()->unique()->constrained()->restrictOnDelete();
            $table->uuid('reference')->nullable()->unique();
            $table->bigInteger('amount');
            $table->string('reason', 255);
            $table->timestamps();
        });
        Schema::create('fleet_announcements', function (Blueprint $table) {
            $table->id();
            $table->string('title', 150);
            $table->text('message');
            $table->boolean('published')->default(false);
            $table->timestamps();
        });
        Schema::create('announcement_reads', function (Blueprint $table) {
            $table->foreignId('announcement_id')->constrained('fleet_announcements')->cascadeOnDelete();
            $table->foreignId('driver_id')->constrained()->restrictOnDelete();
            $table->timestamp('read_at');
            $table->primary(['announcement_id', 'driver_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('announcement_reads');
        Schema::dropIfExists('fleet_announcements');
        Schema::dropIfExists('wallet_entries');
        Schema::table('fleet_settings', function (Blueprint $table) {
            $table->dropColumn(['commission_mmk', 'minimum_version', 'android_store_url', 'ios_store_url', 'tile_template', 'tile_attribution', 'tile_attribution_url']);
        });
        Schema::table('trips', function (Blueprint $table) {
            $table->dropColumn('status');
        });
        Schema::table('extra_charge_presets', function (Blueprint $table) {
            $table->dropColumn('icon');
        });
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->dropColumn('area');
        });
    }
};
