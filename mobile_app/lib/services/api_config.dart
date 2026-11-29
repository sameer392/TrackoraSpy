/// Base URL of the TrackoraSpy backend API.
///
/// Defaults to the Android emulator's alias for the host machine
/// (10.0.2.2). Override per run or per build with:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com/api
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api',
);
