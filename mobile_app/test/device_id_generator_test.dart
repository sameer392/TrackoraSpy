import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/services/device_id_generator.dart';

void main() {
  final pattern = RegExp(r'^DEV-[A-HJ-NP-Z2-9]{8}$');

  test('generated IDs have the DEV- prefix and eight unambiguous characters', () {
    for (var i = 0; i < 200; i++) {
      expect(generateDeviceId(), matches(pattern));
    }
  });

  test('a seeded generator is reproducible', () {
    expect(generateDeviceId(random: Random(42)), generateDeviceId(random: Random(42)));
  });

  test('consecutive IDs differ', () {
    final ids = {for (var i = 0; i < 100; i++) generateDeviceId()};
    expect(ids, hasLength(100));
  });
}
