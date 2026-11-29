import 'dart:math';

/// Characters for generated IDs. Ambiguous characters (0, O, 1, I) are left
/// out so IDs are easy to read aloud and copy.
const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Returns a new device ID such as `DEV-7KQ2M9XB`.
///
/// Eight characters from a 32-character alphabet give about 10^12 values.
/// The backend still enforces uniqueness, so a collision is reported on
/// enroll rather than silently accepted.
String generateDeviceId({Random? random}) {
  final source = random ?? Random.secure();
  final suffix = List.generate(
    8,
    (_) => _alphabet[source.nextInt(_alphabet.length)],
  ).join();
  return 'DEV-$suffix';
}
