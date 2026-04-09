import 'package:flutter/material.dart';

import '../../../models/transaction.dart';
import '../../../utils/currency_formatter.dart';
import '../../../utils/date_formatter.dart';

class RecentTransactionTile extends StatelessWidget {
  const RecentTransactionTile({
    super.key,
    required this.transaction,
    required this.onTap,
  });

  final Transaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isIncome = transaction.type == TransactionType.income;

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: isIncome
              ? theme.colorScheme.tertiaryContainer
              : theme.colorScheme.errorContainer,
          child: Icon(
            _iconFor(transaction.category),
            color: isIncome
                ? theme.colorScheme.onTertiaryContainer
                : theme.colorScheme.onErrorContainer,
          ),
        ),
        title: Text(transaction.title),
        subtitle: Text(DateFormatter.compact(transaction.date)),
        trailing: Text(
          '${isIncome ? '+' : '-'} ${CurrencyFormatter.format(transaction.amount)}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color:
                isIncome ? theme.colorScheme.primary : theme.colorScheme.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  IconData _iconFor(FinanceCategory category) {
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
}
