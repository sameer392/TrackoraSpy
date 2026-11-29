<?php

namespace Tests;

use App\Models\CameraSession;
use App\Models\FamilyDevice;
use App\Models\User;
use Database\Factories\CameraSessionFactory;
use Database\Factories\FamilyDeviceFactory;
use Database\Factories\UserFactory;
use Illuminate\Foundation\Testing\LazilyRefreshDatabase;
use Orchestra\Testbench\TestCase as Orchestra;

class TestCase extends Orchestra
{
    use LazilyRefreshDatabase;

    /**
     * Set application configuration.
     */
    protected function getPackageProviders($app): array
    {
        return [
            \Laravel\Sanctum\SanctumServiceProvider::class,
            \App\Providers\AppServiceProvider::class,
        ];
    }

    protected function getEnvVariables(): array
    {
        return [
            'APP_KEY' => 'base64:'.base64_encode(str_repeat('a', 32)),
            'DB_CONNECTION' => 'sqlite',
            // Add any environment variables needed here
        ];
    }

    /**
     * Load database migrations.
     */
    protected function defineDatabaseMigrations(): void
    {
        $this->loadMigrationsFrom(dirname(__DIR__).'/database/migrations');
    }

    /**
     * Define route configurations using the application.
     */
    protected function defineRoutes($router): void
    {
        \Illuminate\Support\Facades\Route::middleware('api')
            ->prefix('api')
            ->group(dirname(__DIR__).'/routes/api.php');

        \Illuminate\Support\Facades\Route::middleware('web')
            ->group(dirname(__DIR__).'/routes/web.php');
    }

    /**
     * Define environment setup.
     */
    protected function getEnvironmentSetUp($app): void
    {
        $app->config['session.lifetime'] = 120;
        // Mirror the route middleware alias from bootstrap/app.php.
        $app['router']->aliasMiddleware('account', \App\Http\Middleware\EnsureAccountToken::class);
        $app->config['app.key'] = 'base64:'.base64_encode(str_repeat('a', 32));
        // Testbench does not load the project's config/auth.php, so mirror its Sanctum guard.
        $app->config['auth.guards.sanctum'] = [
            'driver' => 'sanctum',
            'provider' => null,
        ];
        // Add any other necessary configurations here
    }

    /**
     * Load fixtures into the database before running tests.
     */
    public function loadFixtures(): void
    {
        // Load fixtures if needed
    }
}
