<?php

use Illuminate\Database\Migrations\Migration;
use App\Models\Driver;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('trips', function (Blueprint $table) {
            $table->string('driver_name')->nullable();
            $table->string('driver_registration', 40)->nullable();
            $table->dropForeign(['driver_id']);
        });
        Schema::table('trips', function (Blueprint $table) {
            $table->foreignId('driver_id')->nullable()->change();
            $table->foreign('driver_id')->references('id')->on('drivers')->nullOnDelete();
        });
        Schema::table('wallet_entries', function (Blueprint $table) {
            $table->string('driver_name')->nullable();
            $table->string('driver_registration', 40)->nullable();
            $table->dropForeign(['driver_id']);
            $table->dropForeign(['wallet_id']);
        });
        Schema::table('wallet_entries', function (Blueprint $table) {
            $table->foreignId('driver_id')->nullable()->change();
            $table->foreignId('wallet_id')->nullable()->change();
            $table->foreign('driver_id')->references('id')->on('drivers')->nullOnDelete();
            $table->foreign('wallet_id')->references('id')->on('driver_wallets')->nullOnDelete();
        });

        $this->purgeLegacyAccounts();
    }

    public function purgeLegacyAccounts(): void
    {
        // Purge accounts deleted by older versions, keeping trip and ledger snapshots.
        DB::table('drivers')->whereNotNull('deleted_at')->orderBy('id')->chunkById(100, function ($drivers) {
            foreach ($drivers as $driver) {
                DB::transaction(function () use ($driver) {
                    $snapshot = [
                        'driver_name' => $driver->name,
                        'driver_registration' => $driver->registration ?? $driver->archived_registration,
                    ];
                    DB::table('trips')->where('driver_id', $driver->id)->update($snapshot);
                    DB::table('wallet_entries')->where('driver_id', $driver->id)->update($snapshot);
                    DB::table('announcement_reads')->where('driver_id', $driver->id)->delete();
                    DB::table('personal_access_tokens')->where('tokenable_type', Driver::class)
                        ->where('tokenable_id', $driver->id)->delete();
                    DB::table('driver_wallets')->where('driver_id', $driver->id)->delete();
                    DB::table('drivers')->where('id', $driver->id)->delete();
                });
                if ($driver->profile_photo_path) {
                    Storage::disk('local')->delete($driver->profile_photo_path);
                }
            }
        });
    }

    public function down(): void
    {
        throw new RuntimeException('Permanent driver deletion cannot be reversed.');
    }
};
