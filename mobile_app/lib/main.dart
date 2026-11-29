import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/auth_providers.dart';
import 'providers/device_mode_providers.dart';
import 'screens/devices_screen.dart';
import 'screens/login_screen.dart';
import 'screens/monitored_device_screen.dart';
import 'services/monitor_service.dart';
import 'services/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
  await configureMonitorService();
  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TrackoraSpy',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const _RootGate(),
    );
  }
}

/// A phone registered as a monitored device opens the monitored screen.
/// Any other phone goes through the account sign-in.
class _RootGate extends ConsumerWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(deviceModeControllerProvider.select((s) => s.status));
    switch (mode) {
      case DeviceModeStatus.restoring:
        return const _SplashScreen();
      case DeviceModeStatus.registered:
        return const MonitoredDeviceScreen();
      case DeviceModeStatus.notRegistered:
        return const _AuthGate();
    }
  }
}

/// Shows the login screen until the user is signed in.
class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(authControllerProvider.select((s) => s.status));
    switch (status) {
      case AuthStatus.restoring:
        return const _SplashScreen();
      case AuthStatus.signedIn:
        return const DevicesScreen();
      case AuthStatus.signedOut:
      case AuthStatus.submitting:
        return const LoginScreen();
    }
  }
}

/// Shown briefly at startup while saved sign-ins are checked.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(key: Key('splash-progress')),
      ),
    );
  }
}
