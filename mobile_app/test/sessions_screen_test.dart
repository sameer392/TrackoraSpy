import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/camera_session.dart';
import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/providers/session_providers.dart';
import 'package:mobile_app/screens/sessions_screen.dart';
import 'package:mobile_app/services/session_api.dart';

import 'support/fakes.dart';

/// In-memory session API that changes status the way the backend does.
class FakeSessionApi extends SessionApi {
  FakeSessionApi(this.sessions) : super(Dio());

  final List<CameraSession> sessions;
  final List<String> requestedCodes = [];

  @override
  Future<List<CameraSession>> listSessions({required String token}) async {
    return List.of(sessions);
  }

  @override
  Future<void> requestSession({
    required String token,
    required String deviceCode,
  }) async {
    requestedCodes.add(deviceCode);
    sessions.add(CameraSession(
      id: sessions.length + 1,
      deviceId: 9,
      requestedByUserId: 1,
      status: 'requested',
    ));
  }

  @override
  Future<void> acceptSession({required String token, required int id}) async {
    _update(id, 'active');
  }

  @override
  Future<void> denySession({required String token, required int id}) async {
    _update(id, 'denied');
  }

  @override
  Future<void> endSession({required String token, required int id}) async {
    _update(id, 'ended');
  }

  @override
  Future<void> cancelSession({required String token, required int id}) async {
    sessions.removeWhere((session) => session.id == id);
  }

  void _update(int id, String status) {
    final index = sessions.indexWhere((session) => session.id == id);
    final old = sessions[index];
    sessions[index] = CameraSession(
      id: old.id,
      deviceId: old.deviceId,
      requestedByUserId: old.requestedByUserId,
      status: status,
    );
  }
}

/// Sessions: 1 is a request for the user's device 1 (incoming);
/// 2 is the user's own request for device 5 (outgoing);
/// 3 is an active session on device 1.
List<CameraSession> _seedSessions() => [
      const CameraSession(id: 1, deviceId: 1, requestedByUserId: 2, status: 'requested'),
      const CameraSession(id: 2, deviceId: 5, requestedByUserId: 1, status: 'requested'),
      const CameraSession(id: 3, deviceId: 1, requestedByUserId: 2, status: 'active'),
    ];

Widget _screen({required FakeSessionApi sessionApi}) {
  return ProviderScope(
    overrides: [
      sessionApiProvider.overrideWithValue(sessionApi),
      deviceApiProvider.overrideWithValue(FakeDeviceApi(devices: [
        const FamilyDevice(
          id: 1,
          deviceName: 'Asha Phone',
          deviceId: 'DEV-001',
          status: 'active',
        ),
      ])),
      tokenStorageProvider.overrideWithValue(FakeTokenStorage()..saved = 'tok-123'),
    ],
    child: const MaterialApp(home: SessionsScreen()),
  );
}

void main() {
  testWidgets('groups sessions into incoming, outgoing, and active with their actions',
      (tester) async {
    await tester.pumpWidget(_screen(sessionApi: FakeSessionApi(_seedSessions())));
    await tester.pumpAndSettle();

    expect(find.text('Requests for your devices'), findsOneWidget);
    expect(find.text('Your requests'), findsOneWidget);
    expect(find.text('Active sessions'), findsOneWidget);
    expect(find.byKey(const Key('accept-1')), findsOneWidget);
    expect(find.byKey(const Key('deny-1')), findsOneWidget);
    expect(find.byKey(const Key('cancel-2')), findsOneWidget);
    expect(find.byKey(const Key('end-3')), findsOneWidget);
  });

  testWidgets('accepting an incoming request makes it an active session', (tester) async {
    await tester.pumpWidget(_screen(sessionApi: FakeSessionApi(_seedSessions())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('accept-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('accept-1')), findsNothing);
    expect(find.byKey(const Key('end-1')), findsOneWidget);
  });

  testWidgets('denying an incoming request removes it from the list', (tester) async {
    await tester.pumpWidget(_screen(sessionApi: FakeSessionApi(_seedSessions())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deny-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('session-1')), findsNothing);
  });

  testWidgets('cancelling your own request removes it', (tester) async {
    await tester.pumpWidget(_screen(sessionApi: FakeSessionApi(_seedSessions())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cancel-2')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('session-2')), findsNothing);
  });

  testWidgets('ending an active session removes it from the list', (tester) async {
    await tester.pumpWidget(_screen(sessionApi: FakeSessionApi(_seedSessions())));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('end-3')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('session-3')), findsNothing);
  });

  testWidgets('requesting by device ID sends the code and confirms', (tester) async {
    final api = FakeSessionApi([]);
    await tester.pumpWidget(_screen(sessionApi: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('request-session')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('request-device-code')), ' DEV-SHARE01 ');
    await tester.tap(find.byKey(const Key('request-submit')));
    await tester.pumpAndSettle();

    expect(api.requestedCodes, ['DEV-SHARE01']);
    expect(find.text('Session requested.'), findsOneWidget);
    expect(find.byKey(const Key('session-1')), findsOneWidget);
  });

  testWidgets('shows an empty state when there are no sessions', (tester) async {
    await tester.pumpWidget(_screen(sessionApi: FakeSessionApi([])));
    await tester.pumpAndSettle();

    expect(find.text('No sessions yet.'), findsOneWidget);
  });
}
