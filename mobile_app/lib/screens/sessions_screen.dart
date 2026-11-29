import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../models/camera_session.dart';
import '../providers/session_providers.dart';
import 'live_view_screen.dart';
import 'request_session_screen.dart';

/// Shows camera session requests and running sessions.
class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({super.key});

  Future<void> _openRequestForm(BuildContext context) async {
    final requested = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const RequestSessionScreen()),
    );
    if (requested == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session requested.')),
      );
    }
  }

  /// Runs [action] and shows any error from the server in a snackbar.
  static Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsControllerProvider);
    final controller = ref.read(sessionsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Sessions')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('request-session'),
        icon: const Icon(Icons.videocam),
        label: const Text('Request session'),
        onPressed: () => _openRequestForm(context),
      ),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: sessions.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _Message(
            text: error.toString(),
            keyName: 'sessions-error',
            onRetry: controller.refresh,
          ),
          data: (view) {
            if (view.isEmpty) {
              return const _Message(text: 'No sessions yet.');
            }
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (view.incoming.isNotEmpty) ...[
                  const _SectionHeader('Requests for your devices'),
                  for (final session in view.incoming)
                    _SessionTile(
                      session: session,
                      actions: [
                        TextButton(
                          key: Key('deny-${session.id}'),
                          onPressed: () => _run(
                            context,
                            () => controller.deny(session.id),
                          ),
                          child: const Text('Deny'),
                        ),
                        FilledButton(
                          key: Key('accept-${session.id}'),
                          onPressed: () => _run(
                            context,
                            () => controller.accept(session.id),
                          ),
                          child: const Text('Accept'),
                        ),
                      ],
                    ),
                ],
                if (view.outgoing.isNotEmpty) ...[
                  const _SectionHeader('Your requests'),
                  for (final session in view.outgoing)
                    _SessionTile(
                      session: session,
                      actions: [
                        TextButton(
                          key: Key('cancel-${session.id}'),
                          onPressed: () => _run(
                            context,
                            () => controller.cancel(session.id),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                ],
                if (view.active.isNotEmpty) ...[
                  const _SectionHeader('Active sessions'),
                  for (final session in view.active)
                    _SessionTile(
                      session: session,
                      actions: [
                        if (view.viewable.any((s) => s.id == session.id))
                          TextButton(
                            key: Key('watch-${session.id}'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LiveViewScreen(sessionId: session.id),
                              ),
                            ),
                            child: const Text('Watch'),
                          ),
                        FilledButton.tonal(
                          key: Key('end-${session.id}'),
                          onPressed: () => _run(
                            context,
                            () => controller.end(session.id),
                          ),
                          child: const Text('End'),
                        ),
                      ],
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.actions});

  final CameraSession session;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('session-${session.id}'),
      leading: const Icon(Icons.videocam_outlined),
      title: Text('Device ${session.deviceId}'),
      subtitle: Text(_describe(session)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: actions,
      ),
    );
  }

  static String _describe(CameraSession session) {
    switch (session.status) {
      case 'requested':
        return 'Waiting for a response';
      case 'active':
        return 'In progress';
      default:
        return session.status;
    }
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.keyName, this.onRetry});

  final String text;
  final String? keyName;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 120),
        Text(
          text,
          textAlign: TextAlign.center,
          key: keyName == null ? null : Key(keyName!),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          Center(
            child: FilledButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ),
        ],
      ],
    );
  }
}
