import 'package:flutter/material.dart';

import '../../../models/transaction.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/date_formatter.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onTap,
  });

  final Transaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final income = transaction.type == TransactionType.income;
    final flags = <String>[];
    if (transaction.isRecurring) {
      flags.add('Recorrente');
    }
    if ((transaction.installmentTotal ?? 0) > 1) {
      final current = transaction.installmentIndex ?? 1;
      final total = transaction.installmentTotal ?? 1;
      flags.add('$current/$total');
    }

    final subtitle = [
      _categoryLabel(transaction.category),
      DateFormatter.compact(transaction.date),
      if (flags.isNotEmpty) flags.join(' • '),
    ].join(' • ');

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: income
            ? theme.colorScheme.tertiaryContainer
            : theme.colorScheme.errorContainer,
        child: Icon(
          _iconForCategory(transaction.category),
          color: income
              ? theme.colorScheme.onTertiaryContainer
              : theme.colorScheme.onErrorContainer,
        ),
      ),
      title: Text(transaction.title),
      subtitle: Text(subtitle),
      trailing: Text(
        '${income ? '+' : '-'} ${CurrencyFormatter.format(transaction.amount)}',
        style: theme.textTheme.titleSmall?.copyWith(
          color: income ? theme.colorScheme.primary : theme.colorScheme.error,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  IconData _iconForCategory(FinanceCategory category) {
    switch (category) {
      case FinanceCategory.food:
        return Icons.restaurant;
      case FinanceCategory.transport:
        return Icons.directions_bus;
      case FinanceCategory.leisure:
        return Icons.movie;
      case FinanceCategory.health:
        return Icons.health_and_safety;
      case FinanceCategory.housing:
        return Icons.home_work;
      case FinanceCategory.education:
        return Icons.school;
      case FinanceCategory.salary:
        return Icons.payments;
      case FinanceCategory.other:
        return Icons.category;
    }
  }

  String _categoryLabel(FinanceCategory category) {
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
}
