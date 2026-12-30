<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('fare_presets', function (Blueprint $table) {
            $table->unsignedInteger('one_drop_mmk')->default(500);
        });
        Schema::table('extra_charge_presets', function (Blueprint $table) {
            $table->boolean('show_price')->default(true);
        });
        Schema::table('drivers', function (Blueprint $table) {
            $table->string('address')->nullable();
            $table->string('car_type', 10)->nullable();
        });
        Schema::create('active_trips', function (Blueprint $table) {
            $table->id();
            $table->foreignId('driver_id')->nullable()->constrained('drivers')->nullOnDelete();
            $table->uuid('client_id');
            $table->foreignId('trip_id')->nullable()->constrained('trips')->nullOnDelete();
            $table->string('status', 16)->default('active');
            $table->json('fare_snapshot');
            $table->json('authorized_charges');
            $table->json('charge_icons')->nullable();
            $table->timestamp('started_at');
            $table->timestamp('ended_at')->nullable();
            $table->timestamp('last_received_at')->nullable();
            $table->timestamps();
            $table->unique(['driver_id', 'client_id']);
            $table->index('status');
        });
        Schema::create('location_samples', function (Blueprint $table) {
            $table->id();
            $table->foreignId('active_trip_id')->constrained()->cascadeOnDelete();
            $table->unsignedBigInteger('sequence');
            $table->double('latitude');
            $table->double('longitude');
            $table->float('accuracy_m')->nullable();
            $table->timestamp('recorded_at');
            $table->timestamps();
            $table->unique(['active_trip_id', 'sequence']);
        });
        Schema::create('charge_events', function (Blueprint $table) {
            $table->id();
            $table->foreignId('active_trip_id')->constrained()->cascadeOnDelete();
            $table->uuid('event_id');
            $table->string('type', 20);
            $table->string('label', 100);
            $table->string('icon', 20)->nullable();
            $table->unsignedInteger('amount_mmk');
            $table->timestamp('occurred_at');
            $table->double('latitude')->nullable();
            $table->double('longitude')->nullable();
            $table->float('accuracy_m')->nullable();
            $table->string('fix_status', 10);
            $table->timestamps();
            $table->unique(['active_trip_id', 'event_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('charge_events');
        Schema::dropIfExists('location_samples');
        Schema::dropIfExists('active_trips');
        Schema::table('drivers', fn (Blueprint $table) => $table->dropColumn(['address', 'car_type']));
        Schema::table('extra_charge_presets', fn (Blueprint $table) => $table->dropColumn('show_price'));
        Schema::table('fare_presets', fn (Blueprint $table) => $table->dropColumn('one_drop_mmk'));
    }
};
