<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /** Firebase token of the monitored phone, used to wake it for live view. */
    public function up(): void
    {
        Schema::table('family_devices', function (Blueprint $table) {
            $table->string('push_token', 512)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('family_devices', function (Blueprint $table) {
            $table->dropColumn('push_token');
        });
    }
};
