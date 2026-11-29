import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/main.dart';
import 'package:mobile_app/providers/monitor_providers.dart';
import 'package:mobile_app/models/login_result.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_mode_providers.dart';
import 'package:mobile_app/providers/live_providers.dart';
import 'package:mobile_app/screens/live_view_screen.dart';
import 'package:mobile_app/services/live_session.dart';

import 'support/fakes.dart';

void main() {
  group('StreamSupervisor', () {
    test('starts one stream per active session and stops it when the session ends',
        () async {
      final created = <FakeLiveSession>[];
      final supervisor = StreamSupervisor((id) {
        final session = FakeLiveSession(id);
        created.add(session);
        return session;
      });

      await supervisor.sync({5});
      await supervisor.sync({5});
      expect(created, hasLength(1));
      expect(created.single.started, isTrue);
      expect(supervisor.runningCount, 1);

      await supervisor.sync({});
      expect(created.single.stopped, isTrue);
      expect(supervisor.runningCount, 0);
    });

    test('a stream that cannot start is not retried until its session ends',
        () async {
      var attempts = 0;
      final supervisor = StreamSupervisor((id) {
        attempts++;
        return FakeLiveSession(
          id,
          startError: const LiveSessionException('Camera permission is needed.'),
        );
      });

      await supervisor.sync({7});
      await supervisor.sync({7});
      expect(attempts, 1);
      expect(supervisor.lastError, 'Camera permission is needed.');
      expect(supervisor.runningCount, 0);

      await supervisor.sync({});
      await supervisor.sync({7});
      expect(attempts, 2);
    });
  });

  testWidgets('the monitored phone starts sharing when a session is active',
      (tester) async {
    final created = <FakeLiveSession>[];
    final signalApi = FakeSignalApi(activeIds: [5]);
    final storage = FakeTokenStorage()..savedDeviceToken = 'device-token-1';

    await tester.pumpWidget(ProviderScope(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        monitorControlProvider.overrideWithValue(FakeMonitorControl()),
        signalApiProvider.overrideWithValue(signalApi),
        deviceRegistrationApiProvider.overrideWithValue(FakeDeviceRegistrationApi()),
        liveStreamerFactoryProvider.overrideWithValue((token, sessionId) {
          final session = FakeLiveSession(sessionId);
          created.add(session);
          return session;
        }),
      ],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();

    expect(created.map((s) => s.sessionId), [5]);
    expect(find.text('Sharing the camera with 1 viewer'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a camera permission error is shown on the monitored phone',
      (tester) async {
    final storage = FakeTokenStorage()..savedDeviceToken = 'device-token-1';

    await tester.pumpWidget(ProviderScope(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        monitorControlProvider.overrideWithValue(FakeMonitorControl()),
        signalApiProvider.overrideWithValue(FakeSignalApi(activeIds: [9])),
        deviceRegistrationApiProvider.overrideWithValue(FakeDeviceRegistrationApi()),
        liveStreamerFactoryProvider.overrideWithValue((token, sessionId) {
          return FakeLiveSession(
            sessionId,
            startError: const LiveSessionException('Camera permission is needed to share the live view.'),
          );
        }),
      ],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('stream-error')), findsOneWidget);
    expect(find.text('Not sharing the camera'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the live view waits for the camera before showing video', (tester) async {
    final storage = FakeTokenStorage()..saved = 'account-token';

    await tester.pumpWidget(ProviderScope(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        monitorControlProvider.overrideWithValue(FakeMonitorControl()),
        authApiProvider.overrideWithValue(FakeAuthApi(
          result: const LoginResult(token: 'account-token', userName: 'T'),
        )),
        liveViewerFactoryProvider.overrideWithValue(
          (token, sessionId) => FakeLiveSession(sessionId),
        ),
      ],
      child: const MaterialApp(home: LiveViewScreen(sessionId: 3)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Waiting for the camera…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
