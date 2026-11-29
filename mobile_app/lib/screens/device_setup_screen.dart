import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/api_exception.dart';
import '../providers/device_mode_providers.dart';

/// Run on the phone being monitored. Registers it with a code from the
/// owner's app. Pops once registration succeeds.
class DeviceSetupScreen extends ConsumerStatefulWidget {
  const DeviceSetupScreen({super.key});

  @override
  ConsumerState<DeviceSetupScreen> createState() => _DeviceSetupScreenState();
}

class _DeviceSetupScreenState extends ConsumerState<DeviceSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController(text: 'Monitored phone');
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(deviceModeControllerProvider.notifier).register(
            pairingCode: _codeController.text.trim(),
            deviceName: _nameController.text.trim(),
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorMessage = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set up monitored phone')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    "Enter the code shown in the owner's TrackoraSpy app. "
                    'The code works once and expires after 10 minutes.',
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const Key('setup-code'),
                    controller: _codeController,
                    enabled: !_submitting,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Pairing code'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter the pairing code.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('setup-name'),
                    controller: _nameController,
                    enabled: !_submitting,
                    decoration: const InputDecoration(labelText: 'Name for this phone'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter a name for this phone.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  if (_errorMessage != null) ...[
                    Text(
                      _errorMessage!,
                      key: const Key('setup-error'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton(
                    key: const Key('setup-submit'),
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Register this phone'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
