import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../models/family_device.dart';
import '../providers/device_providers.dart';
import '../providers/session_providers.dart';
import 'live_view_screen.dart';

/// Details of one device. The live-view area shows what is happening with
/// this device: a request to approve, a request waiting for the owner, a
/// session to watch or end, or a button to ask for a live view.
class DeviceDetailScreen extends ConsumerStatefulWidget {
  const DeviceDetailScreen({
    super.key,
    required this.device,
    this.refreshInterval = const Duration(seconds: 5),
  });

  final FamilyDevice device;

  /// How often to reload session state while the screen is open.
  final Duration refreshInterval;

  @override
  ConsumerState<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends ConsumerState<DeviceDetailScreen> {
  bool _deleting = false;
  bool _busy = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _refreshTimer = Timer.periodic(widget.refreshInterval, (_) => _refresh());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) {
      await ref.read(sessionsControllerProvider.notifier).refresh();
      await ref.read(devicesControllerProvider.notifier).refresh();
    }
  }

  /// Runs one session action, showing any server message in a snackbar.
  Future<void> _run(Future<void> Function() action, {String? success}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && success != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmAndDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete device?'),
        content: Text(
          '${widget.device.deviceName} will be removed from your account. '
          'It stops being monitored until it is paired again.',
        ),
        actions: [
          TextButton(
            key: const Key('cancel-delete'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _deleting = true);
    try {
      await ref.read(devicesControllerProvider.notifier).delete(widget.device.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final device = widget.device;
    final lastSeen = device.lastSeenAt;
    final view = ref.watch(sessionsControllerProvider).asData?.value;
    // Use the newest copy of this device so the status stays current.
    final current = ref.watch(devicesControllerProvider).asData?.value
            .where((d) => d.id == device.id)
            .firstOrNull ??
        device;

    return Scaffold(
      appBar: AppBar(title: Text(device.deviceName)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Icon(Icons.phone_android, size: 64, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 24),
          _DetailRow(label: 'Device ID', value: device.deviceId),
          _DetailRow(label: 'Status', value: current.presenceLabel),
          _DetailRow(
            label: 'Last seen',
            value: lastSeen == null ? 'Never' : _formatLastSeen(lastSeen),
          ),
          const SizedBox(height: 32),
          _liveViewArea(view),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.tonal(
            key: const Key('delete-device'),
            style: FilledButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            onPressed: _deleting ? null : _confirmAndDelete,
            child: _deleting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Delete device'),
          ),
        ),
      ),
    );
  }

  /// The live-view part of the page. Shows only what applies to this device.
  Widget _liveViewArea(SessionsView? view) {
    final id = widget.device.id;
    if (view == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final active = view.active.where((s) => s.deviceId == id).toList();
    if (active.isNotEmpty) {
      final session = active.first;
      final canWatch = view.viewable.any((s) => s.id == session.id);
      return Column(
        children: [
          const Text('Live view is running.'),
          const SizedBox(height: 12),
          if (canWatch)
            FilledButton.icon(
              key: const Key('watch-live'),
              icon: const Icon(Icons.videocam),
              label: const Text('Watch live view'),
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => LiveViewScreen(sessionId: session.id),
                        ),
                      ),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('end-live'),
            onPressed: _busy
                ? null
                : () => _run(
                      () => ref.read(sessionsControllerProvider.notifier).end(session.id),
                      success: 'Live view ended.',
                    ),
            child: const Text('End live view'),
          ),
        ],
      );
    }

    final incoming = view.incoming.where((s) => s.deviceId == id).toList();
    if (incoming.isNotEmpty) {
      final session = incoming.first;
      return Column(
        children: [
          const Text('Someone has asked to watch this phone.'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('deny-live'),
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => ref.read(sessionsControllerProvider.notifier).deny(session.id),
                            success: 'Request denied.',
                          ),
                  child: const Text('Deny'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('approve-live'),
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => ref.read(sessionsControllerProvider.notifier).accept(session.id),
                            success: 'Approved. The camera will start shortly.',
                          ),
                  child: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      );
    }

    final outgoing = view.outgoing.where((s) => s.deviceId == id).toList();
    if (outgoing.isNotEmpty) {
      final session = outgoing.first;
      return Column(
        children: [
          const Text('Waiting for the owner to approve your request.'),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('cancel-live'),
            onPressed: _busy
                ? null
                : () => _run(
                      () => ref.read(sessionsControllerProvider.notifier).cancel(session.id),
                      success: 'Request cancelled.',
                    ),
            child: const Text('Cancel request'),
          ),
        ],
      );
    }

    return FilledButton.icon(
      key: const Key('request-live-view'),
      icon: const Icon(Icons.videocam),
      label: const Text('Request live view'),
      onPressed: _busy
          ? null
          : () => _run(
                () => ref.read(sessionsControllerProvider.notifier).request(widget.device.deviceId),
                success: 'Live view requested. Waiting for the owner.',
              ),
    );
  }

  static String _formatLastSeen(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: theme.textTheme.labelLarge),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
