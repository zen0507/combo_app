import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/security_service.dart';

/// Reusable PIN & Biometric unlock gate widget.
class PinLockView extends ConsumerStatefulWidget {
  const PinLockView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.biometricEnabled,
    required this.onUnlocked,
  });

  final String title;
  final String subtitle;
  final bool biometricEnabled;
  final VoidCallback onUnlocked;

  @override
  ConsumerState<PinLockView> createState() => _PinLockViewState();
}

class _PinLockViewState extends ConsumerState<PinLockView> {
  String _pin = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
    }
  }

  Future<void> _tryBiometric() async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    final ok = await ref
        .read(securityServiceProvider)
        .authenticateWithBiometrics(reason: widget.subtitle);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      widget.onUnlocked();
    }
  }

  Future<void> _onDigit(String digit) async {
    if (_busy || _pin.length >= 6) return;
    setState(() {
      _error = null;
      _pin += digit;
    });
    if (_pin.length >= 4) {
      final valid = await ref.read(securityServiceProvider).verifyPin(_pin);
      if (!mounted) return;
      if (valid) {
        widget.onUnlocked();
        return;
      }
      if (_pin.length == 6) {
        setState(() {
          _pin = '';
          _error = 'Incorrect PIN. Try again.';
        });
      }
    }
  }

  Future<void> _submitCurrentPin() async {
    if (_pin.length < 4) {
      setState(() => _error = 'Enter at least 4 digits.');
      return;
    }
    final valid = await ref.read(securityServiceProvider).verifyPin(_pin);
    if (!mounted) return;
    if (valid) {
      widget.onUnlocked();
    } else {
      setState(() {
        _pin = '';
        _error = 'Incorrect PIN. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 36,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.title,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.subtitle,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),

              // PIN dots indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 6; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _pin.length
                            ? colorScheme.primary
                            : colorScheme.surfaceContainerHighest,
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 20,
                child: _error != null
                    ? Text(
                        _error!,
                        style: TextStyle(color: colorScheme.error, fontSize: 13),
                      )
                    : null,
              ),
              const SizedBox(height: 10),

              // Keypad
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final d in row)
                        _PinKey(
                          label: d,
                          onTap: () => _onDigit(d),
                        ),
                    ],
                  ),
                ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  widget.biometricEnabled
                      ? _PinIconKey(
                          icon: Icons.fingerprint,
                          tooltip: 'Use Biometrics',
                          onTap: _tryBiometric,
                        )
                      : _PinIconKey(
                          icon: Icons.check,
                          tooltip: 'Unlock',
                          onTap: _submitCurrentPin,
                        ),
                  _PinKey(label: '0', onTap: () => _onDigit('0')),
                  _PinIconKey(
                    icon: Icons.backspace_outlined,
                    tooltip: 'Backspace',
                    onTap: () {
                      if (_pin.isNotEmpty) {
                        setState(() => _pin = _pin.substring(0, _pin.length - 1));
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      height: 54,
      child: FilledButton.tonal(
        onPressed: onTap,
        child: Text(
          label,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _PinIconKey extends StatelessWidget {
  const _PinIconKey({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      height: 54,
      child: IconButton.filledTonal(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon),
      ),
    );
  }
}

/// Dialog allowing the user to set or change their 4-6 digit security PIN.
Future<String?> showPinSetupDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _PinSetupDialog(),
  );
}

class _PinSetupDialog extends StatefulWidget {
  const _PinSetupDialog();

  @override
  State<_PinSetupDialog> createState() => _PinSetupDialogState();
}

class _PinSetupDialogState extends State<_PinSetupDialog> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinController.text.trim();
    final confirm = _confirmController.text.trim();
    if (pin.length < 4 || pin.length > 6 || int.tryParse(pin) == null) {
      setState(() => _error = 'Enter a 4 to 6 digit numeric PIN.');
      return;
    }
    if (pin != confirm) {
      setState(() => _error = 'PINs do not match.');
      return;
    }
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set Security PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _pinController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Enter 4-6 digit PIN',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Confirm PIN',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Save PIN'),
        ),
      ],
    );
  }
}
