<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('drivers', function (Blueprint $table) {
            $table->string('login_phone', 20)->nullable()->unique();
            $table->string('password')->nullable();
            $table->softDeletes();
        });

        Schema::create('extra_charge_presets', function (Blueprint $table) {
            $table->id();
            $table->string('label', 100);
            $table->unsignedInteger('amount');
            $table->boolean('enabled')->default(true);
            $table->timestamps();
        });

        Schema::table('trips', function (Blueprint $table) {
            $table->json('route_points')->nullable();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('trips', function (Blueprint $table) {
            $table->dropColumn('route_points');
        });
        Schema::dropIfExists('extra_charge_presets');
        Schema::table('drivers', function (Blueprint $table) {
            $table->dropUnique(['login_phone']);
            $table->dropColumn(['login_phone', 'password', 'deleted_at']);
        });
    }
};
