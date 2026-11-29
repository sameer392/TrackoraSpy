import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/family_device.dart';
import '../providers/auth_providers.dart';
import '../providers/device_providers.dart';
import 'enroll_device_screen.dart';
import 'sessions_screen.dart';

/// Lists the devices enrolled under the signed-in account.
class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  Future<void> _openEnrollForm(BuildContext context) async {
    final enrolled = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EnrollDeviceScreen()),
    );
    if (enrolled == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device enrolled.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(devicesControllerProvider);
    final email = ref.watch(authControllerProvider.select((s) => s.userEmail));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My devices'),
            if (email != null && email.isNotEmpty)
              Text(
                email,
                key: const Key('signed-in-email'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('open-sessions'),
            tooltip: 'Sessions',
            icon: const Icon(Icons.videocam),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SessionsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-device'),
        icon: const Icon(Icons.add),
        label: const Text('Add device'),
        onPressed: () => _openEnrollForm(context),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(devicesControllerProvider.notifier).refresh(),
        child: devices.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ErrorView(
            message: error.toString(),
            onRetry: () => ref.read(devicesControllerProvider.notifier).refresh(),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const _EmptyView();
            }
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) => _DeviceTile(device: list[index]),
            );
          },
        ),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device});

  final FamilyDevice device;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      key: Key('device-${device.id}'),
      leading: const Icon(Icons.phone_android),
      title: Text(device.deviceName),
      subtitle: Text(
        device.lastSeenAt == null
            ? 'ID ${device.deviceId} · never seen'
            : 'ID ${device.deviceId} · last seen ${_formatLastSeen(device.lastSeenAt!)}',
      ),
      trailing: Text(
        device.status,
        style: theme.textTheme.labelMedium?.copyWith(
          color: device.status == 'active'
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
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

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 160),
        Center(child: Text('No devices yet.')),
        SizedBox(height: 8),
        Center(child: Text('Pull down to refresh.')),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 120),
        Text(
          message,
          textAlign: TextAlign.center,
          key: const Key('devices-error'),
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton(
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ),
      ],
    );
  }
}
