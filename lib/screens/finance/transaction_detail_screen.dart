import 'package:flutter/material.dart';

import '../../models/transaction.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_formatter.dart';

class TransactionDetailScreen extends StatelessWidget {
  const TransactionDetailScreen({
    super.key,
    required this.transaction,
  });

  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    final income = transaction.type == TransactionType.income;

    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes da transacao')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(transaction.title,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 12),
                  Text(
                    '${income ? '+' : '-'} ${CurrencyFormatter.format(transaction.amount)}',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: income
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(label: Text(income ? 'Receita' : 'Despesa')),
                      Chip(label: Text(_categoryLabel(transaction.category))),
                      Chip(
                          label:
                              Text(DateFormatter.withTime(transaction.date))),
                      Chip(label: Text(_sourceLabel(transaction.sourceType))),
                      if (transaction.isRecurring)
                        Chip(
                          label: Text(
                            'Recorrente: ${_recurrenceLabel(transaction.recurrenceInterval)}',
                          ),
                        ),
                      if ((transaction.installmentTotal ?? 0) > 1)
                        Chip(
                          label: Text(
                            'Parcela ${transaction.installmentIndex}/${transaction.installmentTotal}',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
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

  String _sourceLabel(TransactionSourceType sourceType) {
    switch (sourceType) {
      case TransactionSourceType.manual:
        return 'Manual';
      case TransactionSourceType.statementImport:
        return 'Importacao';
      case TransactionSourceType.aiChat:
        return 'IA Chat';
      case TransactionSourceType.toolCall:
        return 'Tool Call';
      case TransactionSourceType.recurringGenerator:
        return 'Recorrencia';
      case TransactionSourceType.investment:
        return 'Investimento';
    }
  }

  String _recurrenceLabel(RecurrenceInterval interval) {
    switch (interval) {
      case RecurrenceInterval.none:
        return 'Nenhuma';
      case RecurrenceInterval.weekly:
        return 'Semanal';
      case RecurrenceInterval.monthly:
        return 'Mensal';
      case RecurrenceInterval.yearly:
        return 'Anual';
    }
  }
}
