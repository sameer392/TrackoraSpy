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
        // Create tokenables table (generic for Sanctum)
        Schema::create('tokenables', function (Blueprint $table) {
            $table->id();
            $table->uuid('type');
            $table->unsignedBigInteger('entity_id')->nullable();
            $table->string('entity_type')->nullable(); // e.g., App\Models\User, App\Models\Device
            $table->timestamps();
            
            $table->index(['entity_type', 'entity_id']);
        });

        // Create tokens table  
        Schema::create('tokens', function (Blueprint $table) {
            $table->id();
            $table->uuid('type');
            $table->unsignedBigInteger('tokenable_id')->nullable();
            $table->string('tokenable_type')->nullable();
            $table->string('name');
            $table->string('token', 64);
            $table->string('abilities', 1000)->nullable();
            $table->timestamp('last_used_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->timestamps();

            $table->index(['tokenable_id', 'tokenable_type']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('tokens');
        Schema::dropIfExists('tokenables');
    }
};