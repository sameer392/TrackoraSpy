import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/main.dart';
import 'package:mobile_app/providers/monitor_providers.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/services/auth_api.dart';

import 'support/fakes.dart';

/// Answers the startup session check with a name, or throws [error].
class RestoreFakeAuthApi extends AuthApi {
  RestoreFakeAuthApi({this.name = 'Asha', this.email = 'asha@example.com', this.error}) : super(Dio());

  final String email;

  final String name;
  final Object? error;
  int userChecks = 0;

  @override
  Future<AuthUser> currentUser({required String token}) async {
    userChecks++;
    if (error != null) {
      throw error!;
    }
    return AuthUser(name: name, email: email);
  }

  @override
  Future<LoginResult> login({required String email, required String password}) {
    throw UnimplementedError('login is not used in restore tests');
  }
}

Widget _app({required RestoreFakeAuthApi api, required FakeTokenStorage storage}) {
  return ProviderScope(
    overrides: [
      authApiProvider.overrideWithValue(api),
      tokenStorageProvider.overrideWithValue(storage),
      monitorControlProvider.overrideWithValue(FakeMonitorControl()),
      deviceApiProvider.overrideWithValue(FakeDeviceApi()),
    ],
    child: const MyApp(),
  );
}

void main() {
  testWidgets('a saved token that still works opens the devices screen without sign-in',
      (tester) async {
    final api = RestoreFakeAuthApi();
    final storage = FakeTokenStorage()..saved = 'tok-123';
    await tester.pumpWidget(_app(api: api, storage: storage));
    await tester.pumpAndSettle();

    expect(api.userChecks, 1);
    expect(find.text('My devices'), findsOneWidget);
    expect(find.text('asha@example.com'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    expect(storage.saved, 'tok-123');
  });

  testWidgets('a rejected saved token is deleted and the login screen explains why',
      (tester) async {
    final api = RestoreFakeAuthApi(error: const SessionExpiredException());
    final storage = FakeTokenStorage()..saved = 'stale-token';
    await tester.pumpWidget(_app(api: api, storage: storage));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
    expect(find.text('Your session has expired. Please sign in again.'), findsOneWidget);
    expect(storage.saved, isNull);
  });

  testWidgets('when the server is unreachable the token is kept and login is shown',
      (tester) async {
    final api = RestoreFakeAuthApi(error: const AuthNetworkException('timeout'));
    final storage = FakeTokenStorage()..saved = 'tok-123';
    await tester.pumpWidget(_app(api: api, storage: storage));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
    expect(find.text('Could not reach the server. Sign in to continue.'), findsOneWidget);
    expect(storage.saved, 'tok-123');
  });

  testWidgets('with no saved token the server is never asked and login is shown',
      (tester) async {
    final api = RestoreFakeAuthApi();
    await tester.pumpWidget(_app(api: api, storage: FakeTokenStorage()));
    await tester.pumpAndSettle();

    expect(api.userChecks, 0);
    expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
  });
}
