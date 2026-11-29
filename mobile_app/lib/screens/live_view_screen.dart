import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../providers/auth_providers.dart';
import '../providers/live_providers.dart';
import '../providers/session_providers.dart';
import '../services/live_session.dart';

/// Shows the live camera of a session this account requested. It checks the
/// session every few seconds and closes the video when the owner ends it.
class LiveViewScreen extends ConsumerStatefulWidget {
  const LiveViewScreen({
    super.key,
    required this.sessionId,
    this.statusInterval = const Duration(seconds: 3),
  });

  final int sessionId;

  /// How often to check whether the session is still active.
  final Duration statusInterval;

  @override
  ConsumerState<LiveViewScreen> createState() => _LiveViewScreenState();
}

class _LiveViewScreenState extends ConsumerState<LiveViewScreen> {
  LiveSession? _viewer;
  String? _token;
  Timer? _statusTimer;
  bool _ended = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    final token = await ref.read(tokenStorageProvider).readToken();
    if (token == null) {
      setState(() => _errorMessage = 'Your session has expired. Please sign in again.');
      return;
    }
    _token = token;
    final viewer = ref.read(liveViewerFactoryProvider)(token, widget.sessionId);
    try {
      await viewer.start();
      if (mounted) {
        setState(() => _viewer = viewer);
        _statusTimer = Timer.periodic(widget.statusInterval, (_) => _checkStatus());
      } else {
        await viewer.stop();
      }
    } on LiveSessionException catch (error) {
      await viewer.stop();
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    }
  }

  /// Ends the video once the session is no longer active.
  Future<void> _checkStatus() async {
    final token = _token;
    if (token == null || _ended) {
      return;
    }
    try {
      final session = await ref
          .read(sessionApiProvider)
          .getSession(token: token, id: widget.sessionId);
      if (session.status != 'active') {
        await _endLocally('The owner ended this session.');
      }
    } on ApiException {
      // The session is gone or no longer accessible; treat it as ended.
      await _endLocally('This session is no longer available.');
    }
  }

  Future<void> _endLocally(String message) async {
    if (_ended) {
      return;
    }
    _ended = true;
    _statusTimer?.cancel();
    await _viewer?.stop();
    if (mounted) {
      setState(() {
        _viewer = null;
        _errorMessage = message;
      });
    }
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _viewer?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewer = _viewer;

    return Scaffold(
      appBar: AppBar(title: const Text('Live view')),
      body: Center(
        child: _errorMessage != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _errorMessage!,
                      key: const Key('live-error'),
                      textAlign: TextAlign.center,
                    ),
                    if (_ended) ...[
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('live-back'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Back to sessions'),
                      ),
                    ],
                  ],
                ),
              )
            : viewer == null
                ? const Text('Connecting…', key: Key('live-connecting'))
                : ValueListenableBuilder<bool>(
                    valueListenable: viewer.connected,
                    builder: (context, connected, _) {
                      final renderer = viewer.renderer;
                      if (!connected || renderer == null) {
                        return const Text(
                          'Waiting for the camera…',
                          key: Key('live-waiting'),
                        );
                      }
                      return RTCVideoView(renderer);
                    },
                  ),
      ),
    );
  }
}
