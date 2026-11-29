# TrackoraSpy Backend API

Laravel 13 API for TrackoraSpy: device enrollment and the camera session request flow, with Sanctum token authentication and audit logging.

## Quick start

```bash
composer install
copy .env.example .env
php artisan key:generate
php artisan migrate
php artisan serve
```

Run the tests:

```bash
php artisan test
```

## Documentation

All technical documentation lives in the top-level [docs/](../docs/) folder:

- [Backend setup and testing](../docs/backend-setup.md)
- [API reference](../docs/api-reference.md)
- [Project status](../docs/PROJECT_STATUS.md)

## Layout

- `app/Http/Controllers/Api/`: `AuthController`, `DeviceController`, `SessionController`
- `app/Policies/`: owner and requester rules for devices and sessions
- `app/Models/`: `User`, `FamilyDevice`, `CameraSession`, `AuditEvent`
- `routes/api.php`: all API routes
- `tests/Feature/`: feature tests (SQLite in memory)
