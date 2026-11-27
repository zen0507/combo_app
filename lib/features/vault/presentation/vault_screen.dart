import 'package:flutter/material.dart';

/// Placeholder shell for Personal Vault (implemented in Phase 4).
class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Vault')),
      body: const Center(
        child: Text('Personal Vault'),
      ),
    );
  }
}
