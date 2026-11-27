import 'package:flutter/material.dart';

/// Placeholder shell for Task Management (implemented in Phase 6).
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Task Management')),
      body: const Center(
        child: Text('Task Management'),
      ),
    );
  }
}
