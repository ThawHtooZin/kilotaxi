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
        Schema::create('driver_wallets', function (Blueprint $table) {
            $table->id();
            $table->foreignId('driver_id')->unique()->constrained()->restrictOnDelete();
            $table->string('currency', 3)->default('MMK');
            $table->timestamps();
        });

        Schema::table('wallet_entries', function (Blueprint $table) {
            $table->foreignId('wallet_id')->nullable()->constrained('driver_wallets')->restrictOnDelete();
        });

        DB::table('drivers')->orderBy('id')->chunkById(500, function ($drivers) {
            foreach ($drivers as $driver) {
                $walletId = DB::table('driver_wallets')->insertGetId([
                    'driver_id' => $driver->id, 'currency' => 'MMK',
                    'created_at' => now(), 'updated_at' => now(),
                ]);
                DB::table('wallet_entries')->where('driver_id', $driver->id)->update(['wallet_id' => $walletId]);
            }
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('wallet_entries', function (Blueprint $table) {
            $table->dropConstrainedForeignId('wallet_id');
        });
        Schema::dropIfExists('driver_wallets');
    }
};
