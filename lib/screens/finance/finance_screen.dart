import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/budget.dart';
import '../../models/transaction.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_formatter.dart';
import 'finance_chat_screen.dart';
import 'investments_screen.dart';
import 'statement_import_screen.dart';
import 'transaction_detail_screen.dart';
import 'widgets/add_transaction_sheet.dart';
import 'widgets/budget_progress_tile.dart';
import 'widgets/category_pie_chart.dart';
import 'widgets/monthly_line_chart.dart';
import 'widgets/transaction_tile.dart';
import '../more/settings_screen.dart';

class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final aiFeaturesEnabled = context
        .select<SettingsProvider, bool>((p) => p.settings.aiFeaturesEnabled);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Financas'),
          actions: [
            IconButton(
              tooltip: 'Importar extrato',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const StatementImportScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.upload_file_outlined),
            ),
            IconButton(
              tooltip: 'Investimentos',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const InvestmentsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.show_chart_outlined),
            ),
            IconButton(
              tooltip: aiFeaturesEnabled
                  ? 'Assistente IA'
                  : 'Ative a IA em Configuracoes',
              onPressed: () {
                if (aiFeaturesEnabled) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FinanceChatScreen(),
                    ),
                  );
                  return;
                }

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      'Ative as funcoes de IA em Configuracoes para usar o assistente.',
                    ),
                    action: SnackBarAction(
                      label: 'Abrir',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
              icon: Icon(
                Icons.smart_toy_outlined,
                color: aiFeaturesEnabled
                    ? null
                    : Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Visao Geral'),
              Tab(text: 'Historico'),
              Tab(text: 'Orcamento'),
            ],
          ),
        ),
        body: Column(
          children: [
            _BalanceHeader(
              balance: finance.currentBalance,
              income: finance.monthlyIncome,
              expense: finance.monthlyExpenses,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TabBarView(
                children: [
                  _OverviewTab(finance: finance),
                  _HistoryTab(finance: finance),
                  _BudgetTab(finance: finance),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openAddTransactionSheet(context),
          icon: const Icon(Icons.add),
          label: const Text('Nova Transacao'),
        ),
      ),
    );
  }

  Future<void> _openAddTransactionSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) {
        return AddTransactionSheet(
          onAdd: (draft) =>
              context.read<FinanceProvider>().addTransactionDraft(draft),
        );
      },
    );
  }
}

class _BalanceHeader extends StatelessWidget {
  const _BalanceHeader({
    required this.balance,
    required this.income,
    required this.expense,
  });

  final double balance;
  final double income;
  final double expense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Saldo atual', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 700),
                tween: Tween(begin: 0, end: balance),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return Text(
                    CurrencyFormatter.format(value),
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.south_west, color: theme.colorScheme.primary),
                  const SizedBox(width: 4),
                  Text('Receitas: ${CurrencyFormatter.format(income)}'),
                  const SizedBox(width: 16),
                  Icon(Icons.north_east, color: theme.colorScheme.error),
                  const SizedBox(width: 4),
                  Text('Despesas: ${CurrencyFormatter.format(expense)}'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.finance});

  final FinanceProvider finance;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        MonthlyLineChart(data: finance.last6Months),
        const SizedBox(height: 12),
        CategoryPieChart(values: finance.expensesByCategory),
      ],
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.finance});

  final FinanceProvider finance;

  @override
  Widget build(BuildContext context) {
    final transactions = finance.transactions;
    if (transactions.isEmpty) {
      return const Center(child: Text('Sem transacoes registradas.'));
    }

    final grouped = _groupByDate(transactions);

    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      children: [
        for (final entry in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
            child: Text(
              entry.key,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final tx in entry.value)
            Dismissible(
              key: ValueKey(tx.id),
              direction: DismissDirection.endToStart,
              confirmDismiss: (_) => _confirmDelete(context),
              onDismissed: (_) => finance.deleteTransaction(tx.id),
              background: Container(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 18),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
              child: Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: TransactionTile(
                  transaction: tx,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            TransactionDetailScreen(transaction: tx),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<bool?> _confirmDelete(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Excluir transacao?'),
          content: const Text('Esta acao nao pode ser desfeita.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
  }

  Map<String, List<Transaction>> _groupByDate(List<Transaction> transactions) {
    final result = <String, List<Transaction>>{};

    for (final tx in transactions) {
      final label = DateFormatter.relativeLabel(tx.date);
      result.putIfAbsent(label, () => <Transaction>[]).add(tx);
    }

    return result;
  }
}

class _BudgetTab extends StatelessWidget {
  const _BudgetTab({required this.finance});

  final FinanceProvider finance;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        for (final category in FinanceCategory.values)
          BudgetProgressTile(
            category: category,
            limit: finance.budgetFor(category)?.limit ?? 1000,
            spent: finance.spentForCategory(category),
            onEdit: () => _editBudget(context, category),
          ),
      ],
    );
  }

  Future<void> _editBudget(
      BuildContext context, FinanceCategory category) async {
    final provider = context.read<FinanceProvider>();
    final current = provider.budgetFor(category)?.limit ?? 1000;
    final controller = TextEditingController(text: current.toStringAsFixed(2));

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Orcamento para ${_label(category)}'),
          content: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: 'R\$ '),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final value =
                    double.tryParse(controller.text.replaceAll(',', '.'));
                if (value != null && value > 0) {
                  await provider
                      .setBudget(Budget(category: category, limit: value));
                }
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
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
}
