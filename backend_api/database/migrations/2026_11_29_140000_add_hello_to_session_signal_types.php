<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Adds 'hello', which a viewer sends to ask the camera for a fresh offer.
     */
    public function up(): void
    {
        Schema::table('session_signals', function (Blueprint $table) {
            $table->enum('type', ['offer', 'answer', 'candidate', 'hello'])->change();
        });
    }

    public function down(): void
    {
        Schema::table('session_signals', function (Blueprint $table) {
            $table->enum('type', ['offer', 'answer', 'candidate'])->change();
        });
    }
};
