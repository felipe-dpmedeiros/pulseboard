import 'package:flutter/material.dart';

import '../../../models/transaction.dart';
import '../../../utils/currency_formatter.dart';

class BudgetProgressTile extends StatelessWidget {
  const BudgetProgressTile({
    super.key,
    required this.category,
    required this.limit,
    required this.spent,
    required this.onEdit,
  });

  final FinanceCategory category;
  final double limit;
  final double spent;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final percent =
        limit == 0 ? 0.0 : (spent / limit).clamp(0.0, 1.0).toDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _label(category),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(onPressed: onEdit, child: const Text('Editar')),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${CurrencyFormatter.format(spent)} de ${CurrencyFormatter.format(limit)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: percent,
              color: _progressColor(context, percent),
            ),
            const SizedBox(height: 6),
            Text('${(percent * 100).toStringAsFixed(0)}% utilizado'),
          ],
        ),
      ),
    );
  }

  String _label(FinanceCategory category) {
    switch (category) {
      case FinanceCategory.food:
        return 'Alimentacao';
      case FinanceCategory.transport:
        return 'Transporte';
      case FinanceCategory.leisure:
        return 'Lazer';
      case FinanceCategory.health:
        return 'Saude';
      case FinanceCategory.housing:
        return 'Moradia';
      case FinanceCategory.education:
        return 'Educacao';
      case FinanceCategory.salary:
        return 'Salario';
      case FinanceCategory.other:
        return 'Outros';
    }
  }

  Color _progressColor(BuildContext context, double percent) {
    final scheme = Theme.of(context).colorScheme;
    if (percent < 0.7) {
      return scheme.primary;
    }
    if (percent < 0.9) {
      return scheme.secondary;
    }
    return scheme.error;
  }
}
