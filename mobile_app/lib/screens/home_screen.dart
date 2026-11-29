import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_providers.dart';

/// Placeholder shown after a successful sign-in. Device and session
/// screens will replace this.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userName = ref.watch(authControllerProvider).userName;

    return Scaffold(
      appBar: AppBar(
        title: const Text('TrackoraSpy'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: Center(
        child: Text(
          userName == null ? 'Signed in' : 'Signed in as $userName',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
