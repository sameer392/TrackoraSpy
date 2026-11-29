# Backend setup and testing

The backend is a Laravel 13 API in `backend_api/`. It uses Laravel Sanctum for token authentication, MySQL for the running application, and in-memory SQLite for automated tests.

## Requirements

- PHP 8.4 (tested on 8.4.27)
- Composer 2.x
- MySQL 8 or later (or a MySQL-compatible server)

## First-time setup

```bash
cd backend_api
composer install
```

Create `.env` from the example and generate the app key:

```bash
copy .env.example .env        # Windows; use cp on macOS/Linux
php artisan key:generate
```

Create the database, then set `DB_DATABASE`, `DB_USERNAME`, and `DB_PASSWORD` in `.env`:

```sql
CREATE DATABASE mspy;
```

Run the migrations and start the server:

```bash
php artisan migrate
php artisan serve
```

The API is at `http://127.0.0.1:8000/api`. See [api-reference.md](api-reference.md) for the endpoints.

## Running the automated tests

```bash
php artisan test
```

Tests use in-memory SQLite and never touch your MySQL database. The suite has 17 tests covering authentication, devices, sessions, and the example test.

## Manual smoke test with curl

Windows PowerShell ships `curl.exe`. These commands work on any platform:

```bash
# Register
curl -X POST http://127.0.0.1:8000/api/register -H "Accept: application/json" -H "Content-Type: application/json" -d "{\"name\":\"Test\",\"email\":\"t@example.com\",\"password\":\"password123\",\"password_confirmation\":\"password123\"}"

# Login: copy the "token" value from the response
curl -X POST http://127.0.0.1:8000/api/login -H "Accept: application/json" -H "Content-Type: application/json" -d "{\"email\":\"t@example.com\",\"password\":\"password123\"}"

# Wrong password returns 401
curl -X POST http://127.0.0.1:8000/api/login -H "Accept: application/json" -H "Content-Type: application/json" -d "{\"email\":\"t@example.com\",\"password\":\"wrong\"}"

# Authenticated request: replace TOKEN with the login token
curl http://127.0.0.1:8000/api/user -H "Accept: application/json" -H "Authorization: Bearer TOKEN"
```

Always send `Accept: application/json`. Postman and Insomnia work the same way.

## Common problems

- **`No application encryption key`**: run `php artisan key:generate`.
- **`Access denied` from MySQL**: check the `DB_*` values in `.env`, then run `php artisan config:clear`.
- **Testbench classes not found**: run `composer install` again so `vendor/` matches `composer.lock`.
