import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/main.dart';
import 'package:mobile_app/providers/monitor_providers.dart';
import 'package:mobile_app/models/api_exception.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_mode_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/providers/live_providers.dart';
import 'package:mobile_app/screens/monitored_device_screen.dart';
import 'package:mobile_app/screens/pair_device_screen.dart';
import 'package:mobile_app/services/auth_api.dart';

import 'support/fakes.dart';

ProviderScope _app({
  required FakeTokenStorage storage,
  AuthApi? authApi,
  FakePairingApi? pairingApi,
  FakeDeviceRegistrationApi? registrationApi,
}) {
  return ProviderScope(
    overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      monitorControlProvider.overrideWithValue(FakeMonitorControl()),
      authApiProvider.overrideWithValue(
        authApi ??
            FakeAuthApi(
              result: const LoginResult(
                token: 'account-token',
                userName: 'Asha',
                userEmail: 't@example.com',
              ),
            ),
      ),
      deviceApiProvider.overrideWithValue(FakeDeviceApi()),
      pairingApiProvider.overrideWithValue(pairingApi ?? FakePairingApi()),
      signalApiProvider.overrideWithValue(FakeSignalApi()),
      deviceRegistrationApiProvider
          .overrideWithValue(registrationApi ?? FakeDeviceRegistrationApi()),
    ],
    child: const MyApp(),
  );
}

void main() {
  group('owner pairs a device', () {
    testWidgets('shows a one-time code for the owner to enter on the other phone',
        (tester) async {
          addTearDown(() => tester.pumpWidget(const SizedBox()));
      final storage = FakeTokenStorage()..saved = 'account-token';
      await tester.pumpWidget(_app(storage: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pair-device')));
      await tester.pumpAndSettle();

      expect(find.byType(PairDeviceScreen), findsOneWidget);
      expect(find.text('7KQ2-M9XB'), findsOneWidget);
      expect(find.textContaining('Each code works once.'), findsOneWidget);
    });

    testWidgets('New code asks the server for another code', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      final pairingApi = FakePairingApi(code: 'AB2K-9XQ4');
      final storage = FakeTokenStorage()..saved = 'account-token';
      await tester.pumpWidget(_app(storage: storage, pairingApi: pairingApi));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pair-device')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new-pairing-code')));
      await tester.pumpAndSettle();

      expect(pairingApi.created, 2);
    });

    testWidgets('a failed code request shows the error', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      final pairingApi = FakePairingApi(
        error: const ApiException('Could not create a code. Check your connection and try again.'),
      );
      final storage = FakeTokenStorage()..saved = 'account-token';
      await tester.pumpWidget(_app(storage: storage, pairingApi: pairingApi));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pair-device')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pair-error')), findsOneWidget);
    });
  });

  group('monitored phone', () {
    testWidgets('registering with a code turns this phone into a monitored device',
        (tester) async {
          addTearDown(() => tester.pumpWidget(const SizedBox()));
      final registration = FakeDeviceRegistrationApi();
      final storage = FakeTokenStorage();
      await tester.pumpWidget(_app(storage: storage, registrationApi: registration));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('setup-monitored-device')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('setup-code')), '7kq2-m9xb');
      await tester.tap(find.byKey(const Key('setup-submit')));
      await tester.pumpAndSettle();

      expect(registration.registeredCodes, ['7kq2-m9xb']);
      expect(storage.savedDeviceToken, 'device-token-1');
      expect(find.text('This phone is registered as a monitored device.'), findsOneWidget);
      expect(find.text('Device ID DEV-FAKE0001'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a rejected code shows the server message and stays on setup',
        (tester) async {
          addTearDown(() => tester.pumpWidget(const SizedBox()));
      final registration = FakeDeviceRegistrationApi(
        registerError: const ApiException('The pairing code is invalid, has expired, or was already used.'),
      );
      final storage = FakeTokenStorage();
      await tester.pumpWidget(_app(storage: storage, registrationApi: registration));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('setup-monitored-device')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('setup-code')), 'BADCODE1');
      await tester.tap(find.byKey(const Key('setup-submit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('setup-error')), findsOneWidget);
      expect(storage.savedDeviceToken, isNull);
    });

    testWidgets('a saved device token opens the monitored screen at startup',
        (tester) async {
          addTearDown(() => tester.pumpWidget(const SizedBox()));
      final registration = FakeDeviceRegistrationApi();
      final storage = FakeTokenStorage()..savedDeviceToken = 'device-token-1';
      await tester.pumpWidget(_app(storage: storage, registrationApi: registration));
      await tester.pumpAndSettle();

      expect(find.byType(MonitoredDeviceScreen), findsOneWidget);
      expect(registration.heartbeatTokens, ['device-token-1']);
      expect(find.byKey(const Key('last-check-in')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the monitored phone sends a heartbeat every minute', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      final registration = FakeDeviceRegistrationApi();
      final storage = FakeTokenStorage()..savedDeviceToken = 'device-token-1';
      await tester.pumpWidget(_app(storage: storage, registrationApi: registration));
      await tester.pumpAndSettle();
      expect(registration.heartbeatTokens, hasLength(1));

      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));

      expect(registration.heartbeatTokens, hasLength(3));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a failed heartbeat is shown on the monitored screen', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      final registration = FakeDeviceRegistrationApi(
        heartbeatError: const ApiException('This device is no longer registered.', unauthorized: true),
      );
      final storage = FakeTokenStorage()..savedDeviceToken = 'device-token-1';
      await tester.pumpWidget(_app(storage: storage, registrationApi: registration));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('check-in-error')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('stopping monitored mode returns the phone to sign-in', (tester) async {
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      final storage = FakeTokenStorage()..savedDeviceToken = 'device-token-1';
      await tester.pumpWidget(_app(storage: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('forget-device')));
      await tester.pumpAndSettle();

      expect(storage.savedDeviceToken, isNull);
      expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
    });
  });
}
