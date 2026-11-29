import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/camera_session.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/live_providers.dart';
import 'package:mobile_app/providers/session_providers.dart';
import 'package:mobile_app/screens/live_view_screen.dart';
import 'package:mobile_app/services/session_api.dart';

import 'support/fakes.dart';

/// Reports the session as [status] when asked.
class StatusSessionApi extends SessionApi {
  StatusSessionApi(this.status) : super(Dio());

  String status;

  @override
  Future<CameraSession> getSession({required String token, required int id}) async {
    return CameraSession(
      id: id,
      deviceId: 1,
      requestedByUserId: 1,
      status: status,
    );
  }
}

void main() {
  testWidgets('the live view closes and says so when the owner ends the session',
      (tester) async {
    final sessionApi = StatusSessionApi('active');
    final viewers = <FakeLiveSession>[];
    final storage = FakeTokenStorage()..saved = 'account-token';

    await tester.pumpWidget(ProviderScope(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        sessionApiProvider.overrideWithValue(sessionApi),
        liveViewerFactoryProvider.overrideWithValue((token, sessionId) {
          final viewer = FakeLiveSession(sessionId);
          viewers.add(viewer);
          return viewer;
        }),
      ],
      child: const MaterialApp(
        home: LiveViewScreen(
          sessionId: 3,
          statusInterval: Duration(seconds: 1),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(viewers.single.started, isTrue);

    sessionApi.status = 'ended';
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(viewers.single.stopped, isTrue);
    expect(find.text('The owner ended this session.'), findsOneWidget);
    expect(find.byKey(const Key('live-back')), findsOneWidget);
  });
}
