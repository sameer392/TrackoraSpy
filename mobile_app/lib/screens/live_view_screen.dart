import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_providers.dart';
import '../providers/live_providers.dart';
import '../services/live_session.dart';

/// Shows the live camera of a session this account requested.
class LiveViewScreen extends ConsumerStatefulWidget {
  const LiveViewScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<LiveViewScreen> createState() => _LiveViewScreenState();
}

class _LiveViewScreenState extends ConsumerState<LiveViewScreen> {
  LiveSession? _viewer;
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
    final viewer = ref.read(liveViewerFactoryProvider)(token, widget.sessionId);
    try {
      await viewer.start();
      if (mounted) {
        setState(() => _viewer = viewer);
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

  @override
  void dispose() {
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
                child: Text(
                  _errorMessage!,
                  key: const Key('live-error'),
                  textAlign: TextAlign.center,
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
