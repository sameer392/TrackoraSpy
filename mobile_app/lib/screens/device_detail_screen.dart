import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../models/family_device.dart';
import '../providers/device_providers.dart';
import '../providers/session_providers.dart';

/// Details of one device, with a delete option at the bottom.
class DeviceDetailScreen extends ConsumerStatefulWidget {
  const DeviceDetailScreen({super.key, required this.device});

  final FamilyDevice device;

  @override
  ConsumerState<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends ConsumerState<DeviceDetailScreen> {
  bool _deleting = false;
  bool _requesting = false;

  /// Asks the device's owner to open a live view, using the device ID shown
  /// on this screen, so nothing needs to be typed.
  Future<void> _requestLiveView() async {
    setState(() => _requesting = true);
    try {
      await ref
          .read(sessionsControllerProvider.notifier)
          .request(widget.device.deviceId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Live view requested. Waiting for the owner.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _requesting = false);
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
          _DetailRow(label: 'Status', value: device.status),
          _DetailRow(
            label: 'Last seen',
            value: lastSeen == null ? 'Never' : _formatLastSeen(lastSeen),
          ),
          const SizedBox(height: 32),
          FilledButton.icon(
            key: const Key('request-live-view'),
            icon: const Icon(Icons.videocam),
            label: const Text('Request live view'),
            onPressed: _requesting ? null : _requestLiveView,
          ),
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
