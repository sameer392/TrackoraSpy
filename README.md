# TrackoraSpy

TrackoraSpy is a family device monitoring app. A parent enrolls a family device and can request a camera session on it. The device owner must accept each request before a session starts, and either side can end it. Every action is recorded in an audit log.

The consent step is part of the design, not an option. Keep it in any change.

## Status

Early development. The backend API is implemented and tested. The mobile app is a scaffold with a welcome screen. See [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) for details.

## Repository layout

```
TrackoraSpy/
├── backend_api/     Laravel 13 API (PHP 8.4, Sanctum tokens, MySQL)
├── mobile_app/      Flutter app (Dart 3.14, Kotlin 2.4, AGP 9.3)
└── docs/            Technical documentation
```

## Documentation

- [Project status](docs/PROJECT_STATUS.md): what works, what is open, and next steps.
- [Backend setup and testing](docs/backend-setup.md): install, configure, run, and test the API.
- [API reference](docs/api-reference.md): endpoints, request bodies, and session states.
- [Mobile app](docs/mobile-app.md): toolchain versions, build commands, and release checklist.

## Quick start

Backend:

```bash
cd backend_api
composer install
copy .env.example .env
php artisan key:generate
php artisan migrate
php artisan serve
```

Mobile:

```bash
cd mobile_app
flutter pub get
flutter run
```

Automated backend tests:

```bash
cd backend_api
php artisan test
```

## Requirements

- PHP 8.4, Composer 2, MySQL 8+
- Flutter 3.50 (stable), Dart 3.14
- Android Studio with the Android SDK for Android builds

## License

Not yet decided.
