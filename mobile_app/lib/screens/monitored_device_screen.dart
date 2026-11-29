import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../providers/device_mode_providers.dart';
import '../providers/live_providers.dart';

/// Shown on a phone registered as a monitored device. Sends a heartbeat when
/// it opens and then once a minute. It also checks for sessions the owner has
/// accepted, and streams the camera for each one while the screen is open.
class MonitoredDeviceScreen extends ConsumerStatefulWidget {
  const MonitoredDeviceScreen({
    super.key,
    this.heartbeatInterval = const Duration(minutes: 1),
    this.sessionPollInterval = const Duration(seconds: 3),
  });

  /// How often to send a heartbeat while the screen is open.
  final Duration heartbeatInterval;

  /// How often to check for sessions that need the camera.
  final Duration sessionPollInterval;

  @override
  ConsumerState<MonitoredDeviceScreen> createState() => _MonitoredDeviceScreenState();
}

class _MonitoredDeviceScreenState extends ConsumerState<MonitoredDeviceScreen> {
  Timer? _timer;
  Timer? _sessionTimer;
  DateTime? _lastCheckIn;
  String? _errorMessage;
  String? _streamMessage;
  late final StreamSupervisor _supervisor;

  @override
  void initState() {
    super.initState();
    _supervisor = StreamSupervisor((sessionId) {
      final token = ref.read(deviceModeControllerProvider).token ?? '';
      return ref.read(liveStreamerFactoryProvider)(token, sessionId);
    });
    _checkIn();
    _timer = Timer.periodic(widget.heartbeatInterval, (_) => _checkIn());
    _checkSessions();
    _sessionTimer = Timer.periodic(widget.sessionPollInterval, (_) => _checkSessions());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sessionTimer?.cancel();
    _supervisor.stopAll();
    super.dispose();
  }

  Future<void> _checkIn() async {
    final token = ref.read(deviceModeControllerProvider).token;
    if (token == null) {
      return;
    }
    try {
      await ref.read(deviceRegistrationApiProvider).heartbeat(token: token);
      if (mounted) {
        setState(() {
          _lastCheckIn = DateTime.now();
          _errorMessage = null;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    }
  }

  Future<void> _checkSessions() async {
    final token = ref.read(deviceModeControllerProvider).token;
    if (token == null) {
      return;
    }
    try {
      final ids = await ref.read(signalApiProvider).activeSessionIds(deviceToken: token);
      await _supervisor.sync(ids.toSet());
      if (mounted) {
        setState(() => _streamMessage = _supervisor.lastError);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _streamMessage = 'Could not check for sessions: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deviceId = ref.watch(deviceModeControllerProvider).deviceId;
    final streaming = _supervisor.runningCount;

    return Scaffold(
      appBar: AppBar(title: const Text('TrackoraSpy')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.phone_android, size: 56, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                'This phone is registered as a monitored device.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              if (deviceId != null) ...[
                const SizedBox(height: 8),
                Text('Device ID $deviceId'),
              ],
              const SizedBox(height: 16),
              Text(
                _lastCheckIn == null
                    ? 'Checking in with the server…'
                    : 'Last check-in ${_formatTime(_lastCheckIn!)}',
                key: const Key('last-check-in'),
              ),
              const SizedBox(height: 8),
              Text(
                streaming == 0
                    ? 'Not sharing the camera'
                    : 'Sharing the camera with $streaming viewer${streaming == 1 ? '' : 's'}',
                key: const Key('stream-status'),
              ),
              if (_streamMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _streamMessage!,
                  key: const Key('stream-error'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _errorMessage!,
                  key: const Key('check-in-error'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 32),
              TextButton(
                key: const Key('forget-device'),
                onPressed: () => ref.read(deviceModeControllerProvider.notifier).forget(),
                child: const Text('Stop using this phone as a monitored device'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)}';
  }
}
