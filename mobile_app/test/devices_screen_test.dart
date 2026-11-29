import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/screens/devices_screen.dart';
import 'package:mobile_app/services/device_api.dart';

import 'support/fakes.dart';

final _phone = FamilyDevice(
  id: 1,
  deviceName: 'Asha Phone',
  deviceId: 'DEV-001',
  status: 'active',
  lastSeenAt: DateTime.utc(2026, 11, 29, 8, 30),
);

const _tablet = FamilyDevice(
  id: 2,
  deviceName: 'Kids Tablet',
  deviceId: 'DEV-002',
  status: 'pending',
  lastSeenAt: null,
);

Widget _screen({required DeviceApi deviceApi, FakeTokenStorage? storage}) {
  final tokenStorage = storage ?? (FakeTokenStorage()..saved = 'tok-123');
  return ProviderScope(
    overrides: [
      deviceApiProvider.overrideWithValue(deviceApi),
      tokenStorageProvider.overrideWithValue(tokenStorage),
    ],
    child: const MaterialApp(home: DevicesScreen()),
  );
}

void main() {
  testWidgets('shows each enrolled device with its name and status', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(_screen(
      deviceApi: FakeDeviceApi(devices: [_phone, _tablet]),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('device-1')), findsOneWidget);
    expect(find.byKey(const Key('device-2')), findsOneWidget);
    expect(find.text('Asha Phone'), findsOneWidget);
    expect(find.text('Kids Tablet'), findsOneWidget);
    expect(find.text('Offline'), findsNWidgets(2));
    expect(find.textContaining('never seen'), findsOneWidget);
  });

  testWidgets('shows an empty state when the account has no devices', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(_screen(deviceApi: FakeDeviceApi()));
    await tester.pumpAndSettle();

    expect(find.text('No devices yet.'), findsOneWidget);
  });

  testWidgets('shows the error and a retry button when loading fails', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(_screen(
      deviceApi: FakeDeviceApi(
        error: const DeviceApiException(
          'Could not load devices. Check your connection and try again.',
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('devices-error')), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('asks the user to sign in again when there is no saved token', (tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpWidget(_screen(
      deviceApi: FakeDeviceApi(devices: [_phone]),
      storage: FakeTokenStorage(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Your session has expired. Please sign in again.'), findsOneWidget);
    expect(find.text('Asha Phone'), findsNothing);
  });
}
