import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/family_device.dart';
import '../providers/device_providers.dart';
import '../services/device_id_generator.dart';

/// Form for enrolling a new device. Pops with `true` after a successful
/// enroll so the caller knows to show a confirmation.
class EnrollDeviceScreen extends ConsumerStatefulWidget {
  const EnrollDeviceScreen({super.key});

  @override
  ConsumerState<EnrollDeviceScreen> createState() => _EnrollDeviceScreenState();
}

class _EnrollDeviceScreenState extends ConsumerState<EnrollDeviceScreen> {
  static const _statuses = ['active', 'inactive', 'pending'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  // The device ID is generated once per form and shown read-only.
  final _deviceIdController = TextEditingController(text: generateDeviceId());
  String _status = 'active';
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _deviceIdController.dispose();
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
      await ref.read(devicesControllerProvider.notifier).enroll(
            deviceName: _nameController.text.trim(),
            deviceId: _deviceIdController.text.trim(),
            status: _status,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on DeviceApiException catch (error) {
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
      appBar: AppBar(title: const Text('Add device')),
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
                  TextFormField(
                    key: const Key('enroll-name'),
                    controller: _nameController,
                    enabled: !_submitting,
                    maxLength: 255,
                    decoration: const InputDecoration(labelText: 'Device name'),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter a name for the device.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('enroll-device-id'),
                    controller: _deviceIdController,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Device ID',
                      helperText: 'Generated automatically.',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter the device ID.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: const Key('enroll-status'),
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final status in _statuses)
                        DropdownMenuItem(value: status, child: Text(status)),
                    ],
                    onChanged: _submitting
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _status = value);
                            }
                          },
                  ),
                  const SizedBox(height: 24),
                  if (_errorMessage != null) ...[
                    Text(
                      _errorMessage!,
                      key: const Key('enroll-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton(
                    key: const Key('enroll-submit'),
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Enroll device'),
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
