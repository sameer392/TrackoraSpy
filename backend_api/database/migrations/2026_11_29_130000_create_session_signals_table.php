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
        Schema::create('session_signals', function (Blueprint $table) {
            $table->id();
            $table->foreignId('camera_session_id')->constrained()->onDelete('cascade');
            $table->enum('from_role', ['device', 'viewer']);
            $table->enum('type', ['offer', 'answer', 'candidate']);
            $table->text('payload');
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('session_signals');
    }
};
