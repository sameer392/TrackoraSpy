# TrackoraSpy — Project Status

Last updated: 2026-11-29. Status reflects the files in this repository and the most recent local test run. The repository has no git history yet.

## Summary

| Area | State |
|---|---|
| Backend API (Laravel 13) | Core endpoints implemented. Automated suite **17/17 passing** locally. |
| Mobile app (Flutter 3.50) | Scaffold only: a welcome screen. Toolchain upgraded; debug APK builds; analyzer and tests clean. |
| Documentation | README and `docs/` in place. |
| Version control | Not committed yet. |

## Backend

Working:
- Register, login (returns `401` for bad credentials), logout, and `GET /api/user`.
- Device enrollment, listing, viewing, and revoking, with owner-only access.
- Camera session request, list, view, accept, deny, end, and cancel, with owner and requester rules.
- Audit events for session and device actions.

Fixed in the latest round:
- Session request looked up the wrong model (`CameraSession` instead of `FamilyDevice`), so the first request for a device returned 404.
- Session policy checked `requester_id` instead of `requested_by_user_id`.
- Logout called a method Sanctum does not provide (`revokeToken()`). It now deletes the current token.
- The base controller lacked the `AuthorizesRequests` trait, so `authorize()` calls failed.
- The default auth guard was `web`, which broke token authorization in this API-only app. The default is now `sanctum`.
- Login returns `401` instead of `422` for bad credentials.
- Test harness: loads the project's migrations and routes, registers the Sanctum provider, sets an app key, and fixes a few test bugs.

Open items:
1. **Duplicate auth controller.** `app/Http/Controllers/AuthController.php` duplicates `app/Http/Controllers/Api/AuthController.php` and is not routed. Confirm nothing uses it, then delete it.
2. **Empty migration.** `database/migrations/2026_10_22_103830_php_artisan_migrate--seed.php` does nothing. Delete it.
3. **Cancel is a hard delete.** `DELETE /api/sessions/{id}` removes the row, so cancelled requests leave no record. The status enum has no `cancelled` value.
4. **Revoked devices are hard-deleted.** Requests for a revoked device fail only because the row is gone.
5. **Dependency advisories.** `composer audit` reported 14 advisories across 6 packages after the Testbench install. Not yet reviewed.
6. **Database name.** The local `.env` uses the MySQL database `mspy`. Rename it on your server if you want the new name everywhere.
7. **Composer package name.** `composer.json` still says `laravel/laravel`.

## Mobile app

- Flutter 3.50.1, Dart 3.14.0 (`sdk: ^3.14.0`), Kotlin 2.4.20, Android Gradle Plugin 9.3.1, Gradle 9.5.0.
- Dependencies upgraded to current majors, including Riverpod 3.x. `flutter_webrtc` stays on its current hotfix.
- `lib/main.dart` shows the welcome screen only. Login, device list, and session screens are not built.
- Declared but unused: `dio`, `flutter_secure_storage`, `flutter_webrtc`.

Open items:
1. The Flutter package name is still `mobile_app`. Rename it when the app is ready for release.
2. The Android `applicationId` and `namespace` are still `com.example.mobile_app`. Change them before publishing.
3. Some plugins have not migrated to Built-in Kotlin. The build still passes.

## Consent and legal

This is a camera-access tool for monitoring a person's device. The design requires the device owner to accept each session request, and every action is audited. Keep that consent step in every future change. Before any release, confirm the legal basis for monitoring in each target market and document how the monitored person is informed.

## Next steps

1. Resolve the open items above (remove the duplicate controller and empty migration first).
2. Build the mobile login, device list, and session screens against the API.
3. Create the GitHub repository contents, commit locally, and push once approved.
