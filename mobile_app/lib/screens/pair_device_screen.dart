import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../providers/auth_providers.dart';
import '../providers/device_mode_providers.dart';
import '../services/pairing_api.dart';

/// Shows a one-time code. The monitored phone enters it to register itself.
class PairDeviceScreen extends ConsumerStatefulWidget {
  const PairDeviceScreen({super.key});

  @override
  ConsumerState<PairDeviceScreen> createState() => _PairDeviceScreenState();
}

class _PairDeviceScreenState extends ConsumerState<PairDeviceScreen> {
  PairingCode? _code;
  bool _loading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _createCode();
  }

  Future<void> _createCode() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final token = await ref.read(tokenStorageProvider).readToken();
      if (token == null) {
        throw const ApiException(
          'Your session has expired. Please sign in again.',
          unauthorized: true,
        );
      }
      final code = await ref.read(pairingApiProvider).createCode(token: token);
      if (mounted) {
        setState(() {
          _code = code;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _errorMessage = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = _code;

    return Scaffold(
      appBar: AppBar(title: const Text('Pair a device')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'On the phone you want to monitor, open TrackoraSpy, choose '
                  '"Set up this phone as a monitored device", and enter this code.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                if (_loading)
                  const CircularProgressIndicator()
                else if (code != null) ...[
                  SelectableText(
                    code.code,
                    key: const Key('pairing-code'),
                    style: theme.textTheme.displaySmall?.copyWith(
                      letterSpacing: 4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Expires at ${_formatTime(code.expiresAt)}. Each code works once.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage!,
                    key: const Key('pair-error'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 32),
                FilledButton(
                  key: const Key('new-pairing-code'),
                  onPressed: _loading ? null : _createCode,
                  child: const Text('New code'),
                ),
              ],
            ),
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
