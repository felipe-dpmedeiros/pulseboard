import 'package:flutter/material.dart';

class QuickActionsRow extends StatelessWidget {
  const QuickActionsRow({
    super.key,
    required this.onCreateTask,
    required this.onCreateTransaction,
  });

  final VoidCallback onCreateTask;
  final VoidCallback onCreateTransaction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: onCreateTask,
            icon: const Icon(Icons.add_task),
            label: const Text('+ Nova Tarefa'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onCreateTransaction,
            icon: const Icon(Icons.payments_outlined),
            label: const Text('R\$ Nova Transacao'),
          ),
        ),
      ],
    );
  }
}
