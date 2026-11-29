import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile_app/models/family_device.dart';
import 'package:mobile_app/providers/auth_providers.dart';
import 'package:mobile_app/providers/device_providers.dart';
import 'package:mobile_app/screens/devices_screen.dart';

import 'support/fakes.dart';

Widget _screen({required FakeDeviceApi deviceApi}) {
  return ProviderScope(
    overrides: [
      deviceApiProvider.overrideWithValue(deviceApi),
      tokenStorageProvider.overrideWithValue(FakeTokenStorage()..saved = 'tok-123'),
    ],
    child: const MaterialApp(home: DevicesScreen()),
  );
}

Future<void> _openForm(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('add-device')));
  await tester.pumpAndSettle();
}

String _deviceIdText(WidgetTester tester) {
  return tester
      .widget<TextFormField>(find.byKey(const Key('enroll-device-id')))
      .controller!
      .text;
}

void main() {
  testWidgets('the add button opens the form with a generated, read-only device ID',
      (tester) async {
    await tester.pumpWidget(_screen(deviceApi: FakeDeviceApi()));
    await tester.pumpAndSettle();

    await _openForm(tester);

    expect(find.byKey(const Key('enroll-submit')), findsOneWidget);
    expect(_deviceIdText(tester), matches(RegExp(r'^DEV-[A-HJ-NP-Z2-9]{8}$')));
    final input = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('enroll-device-id')),
        matching: find.byType(EditableText),
      ),
    );
    expect(input.readOnly, isTrue);
  });

  testWidgets('an empty name shows a validation message and does not submit',
      (tester) async {
    final api = FakeDeviceApi();
    await tester.pumpWidget(_screen(deviceApi: api));
    await tester.pumpAndSettle();
    await _openForm(tester);

    await tester.tap(find.byKey(const Key('enroll-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Enter a name for the device.'), findsOneWidget);
    expect(api.devices, isEmpty);
  });

  testWidgets('a valid form enrolls with the generated ID, returns to the list, and confirms',
      (tester) async {
    final api = FakeDeviceApi();
    await tester.pumpWidget(_screen(deviceApi: api));
    await tester.pumpAndSettle();
    await _openForm(tester);

    final generatedId = _deviceIdText(tester);
    await tester.enterText(find.byKey(const Key('enroll-name')), 'Kids Tablet');
    await tester.tap(find.byKey(const Key('enroll-submit')));
    await tester.pumpAndSettle();

    expect(api.devices, hasLength(1));
    expect(api.devices.single.deviceName, 'Kids Tablet');
    expect(api.devices.single.deviceId, generatedId);
    expect(api.devices.single.status, 'active');
    expect(find.text('Device enrolled.'), findsOneWidget);
    expect(find.byKey(const Key('enroll-submit')), findsNothing);
    expect(find.text('Kids Tablet'), findsOneWidget);
  });

  testWidgets('a server rejection shows its message and stays on the form',
      (tester) async {
    final api = FakeDeviceApi(
      enrollError: const DeviceApiException('The device id has already been taken.'),
    );
    await tester.pumpWidget(_screen(deviceApi: api));
    await tester.pumpAndSettle();
    await _openForm(tester);

    await tester.enterText(find.byKey(const Key('enroll-name')), 'Kids Tablet');
    await tester.tap(find.byKey(const Key('enroll-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('enroll-error')), findsOneWidget);
    expect(find.text('The device id has already been taken.'), findsOneWidget);
    expect(find.byKey(const Key('enroll-submit')), findsOneWidget);
    expect(api.devices, isEmpty);
  });
}
