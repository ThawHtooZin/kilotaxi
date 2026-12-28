<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('drivers', function (Blueprint $table) {
            $table->string('archived_registration', 40)->nullable();
        });

        // Soft-deleted drivers remain linked to trips. Release their unique identifiers.
        DB::table('drivers')->whereNotNull('deleted_at')->update([
            'archived_registration' => DB::raw('registration'),
            'registration' => null,
            'login_phone' => null,
            'password' => null,
        ]);
    }

    public function down(): void
    {
        $archived = DB::table('drivers')->whereNotNull('archived_registration')->get();
        foreach ($archived as $driver) {
            if (DB::table('drivers')->where('registration', $driver->archived_registration)
                ->where('id', '!=', $driver->id)->exists()) {
                throw new RuntimeException('Cannot restore archived registrations that have been reused.');
            }
        }
        foreach ($archived as $driver) {
            DB::table('drivers')->where('id', $driver->id)->update([
                'registration' => $driver->archived_registration,
            ]);
        }
        Schema::table('drivers', function (Blueprint $table) {
            $table->dropColumn('archived_registration');
        });
    }
};
