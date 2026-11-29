import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_mode_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/screens/devices_screen.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('the pairing screen returns to the list once the monitored phone registers',
      (tester) async {
    final deviceApi = FakeDeviceApi(devices: []);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        deviceApiProvider.overrideWithValue(deviceApi),
        pairingApiProvider.overrideWithValue(FakePairingApi(code: 'T4VR-77GV')),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage()..saved = 'tok-123'),
      ],
      child: const MaterialApp(home: DevicesScreen()),
    ));
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pair-device')));
    await tester.pumpAndSettle();
    expect(find.text('T4VR-77GV'), findsOneWidget);

    // The monitored phone registers with the code.
    deviceApi.devices.add(const FamilyDevice(
      id: 9,
      deviceName: 'Monitored phone',
      deviceId: 'DEV-NEW1',
      status: 'active',
    ));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('T4VR-77GV'), findsNothing);
    expect(find.text('Device paired.'), findsOneWidget);
    expect(find.text('Monitored phone'), findsOneWidget);
  });
}
