import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/main.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/services/auth_api.dart';
import 'package:mobile_app/services/token_storage.dart';

/// Returns a canned result or throws the configured exception.
class FakeAuthApi extends AuthApi {
  FakeAuthApi({this.result, this.error}) : super(Dio());

  final LoginResult? result;
  final Object? error;

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    if (error != null) {
      throw error!;
    }
    return result!;
  }
}

/// Keeps the token in memory instead of the platform keystore.
class FakeTokenStorage extends TokenStorage {
  String? saved;

  @override
  Future<void> saveToken(String token) async {
    saved = token;
  }

  @override
  Future<void> deleteToken() async {
    saved = null;
  }
}

Widget _app({required AuthApi api, required TokenStorage storage}) {
  return ProviderScope(
    overrides: [
      authApiProvider.overrideWithValue(api),
      tokenStorageProvider.overrideWithValue(storage),
    ],
    child: const MyApp(),
  );
}

Future<void> _enterCredentialsAndSubmit(WidgetTester tester) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'parent@example.com');
  await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'password123');
  await tester.tap(find.byKey(const Key('login-button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the login screen first', (tester) async {
    await tester.pumpWidget(_app(api: FakeAuthApi(), storage: FakeTokenStorage()));

    expect(find.text('Sign in'), findsWidgets);
    expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Password'), findsOneWidget);
  });

  testWidgets('validates empty fields without calling the API', (tester) async {
    await tester.pumpWidget(_app(api: FakeAuthApi(), storage: FakeTokenStorage()));

    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('successful login stores the token and shows the home screen',
      (tester) async {
    final storage = FakeTokenStorage();
    await tester.pumpWidget(_app(
      api: FakeAuthApi(result: const LoginResult(token: 'tok-123', userName: 'Asha')),
      storage: storage,
    ));

    await _enterCredentialsAndSubmit(tester);

    expect(storage.saved, 'tok-123');
    expect(find.text('Signed in as Asha'), findsOneWidget);
  });

  testWidgets('wrong credentials show an error and keep the login screen',
      (tester) async {
    final storage = FakeTokenStorage();
    await tester.pumpWidget(_app(
      api: FakeAuthApi(error: const InvalidCredentialsException()),
      storage: storage,
    ));

    await _enterCredentialsAndSubmit(tester);

    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    expect(storage.saved, isNull);
  });

  testWidgets('network failure shows a connection error', (tester) async {
    await tester.pumpWidget(_app(
      api: FakeAuthApi(error: const AuthNetworkException('timeout')),
      storage: FakeTokenStorage(),
    ));

    await _enterCredentialsAndSubmit(tester);

    expect(
      find.text('Could not reach the server. Check your connection and try again.'),
      findsOneWidget,
    );
  });
}
