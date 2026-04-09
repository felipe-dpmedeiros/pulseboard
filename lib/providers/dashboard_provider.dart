import 'package:flutter/material.dart';

import '../models/task.dart';
import '../models/transaction.dart';
import 'finance_provider.dart';
import 'investment_provider.dart';
import 'task_provider.dart';

class DashboardProvider extends ChangeNotifier {
  TaskProvider? _taskProvider;
  FinanceProvider? _financeProvider;
  InvestmentProvider? _investmentProvider;

  bool _processingSummary = false;
  String? _processedSummary;
  DateTime? _lastSummaryAt;

  void bind(
    TaskProvider taskProvider,
    FinanceProvider financeProvider,
    InvestmentProvider investmentProvider,
  ) {
    var changed = false;

    if (!identical(_taskProvider, taskProvider)) {
      _taskProvider?.removeListener(_onSourceUpdated);
      _taskProvider = taskProvider;
      _taskProvider?.addListener(_onSourceUpdated);
      changed = true;
    }

    if (!identical(_financeProvider, financeProvider)) {
      _financeProvider?.removeListener(_onSourceUpdated);
      _financeProvider = financeProvider;
      _financeProvider?.addListener(_onSourceUpdated);
      changed = true;
    }

    if (!identical(_investmentProvider, investmentProvider)) {
      _investmentProvider?.removeListener(_onSourceUpdated);
      _investmentProvider = investmentProvider;
      _investmentProvider?.addListener(_onSourceUpdated);
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  int get totalTasks => _taskProvider?.totalCount ?? 0;
  int get completedTasks => _taskProvider?.completedCount ?? 0;
  int get pendingTasks => _taskProvider?.pendingCount ?? 0;
  double get productivity => _taskProvider?.productivityPercent ?? 0;
  List<Task> get upcomingTasks =>
      _taskProvider?.upcomingTasks ?? const <Task>[];

  double get balance => _financeProvider?.currentBalance ?? 0;
  double get monthlyExpenses => _financeProvider?.monthlyExpenses ?? 0;
  double get monthlyIncome => _financeProvider?.monthlyIncome ?? 0;
  Map<FinanceCategory, double> get categoryExpenses =>
      _financeProvider?.expensesByCategory ?? const <FinanceCategory, double>{};
  List<Transaction> get recentTransactions =>
      _financeProvider?.recentTransactions ?? const <Transaction>[];

  double get totalInvested => _investmentProvider?.totalInvested ?? 0;
  double get totalMarketValue => _investmentProvider?.totalMarketValue ?? 0;
  double get investmentsPnL => _investmentProvider?.totalPnL ?? 0;

  bool get processingSummary => _processingSummary;
  DateTime? get lastSummaryAt => _lastSummaryAt;

  String get financialSummaryText {
    if (_processedSummary != null && _processedSummary!.trim().isNotEmpty) {
      return _processedSummary!;
    }

    return _buildQuickSummary();
  }

  Future<void> processFinancialSummary() async {
    if (_processingSummary) {
      return;
    }

    _processingSummary = true;
    notifyListeners();

    try {
      await Future<void>.delayed(const Duration(milliseconds: 650));

      final categories = categoryExpenses.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topCategory = categories.isEmpty
          ? null
          : '${_categoryLabel(categories.first.key)} (${categories.first.value.toStringAsFixed(2)})';

      final delta = monthlyIncome - monthlyExpenses;
      final trendText = delta >= 0
          ? 'Voce gastou menos do que recebeu no periodo.'
          : 'Seus gastos estao acima da receita no periodo.';

      final investText = totalInvested <= 0
          ? 'Sem aportes registrados na carteira ate agora.'
          : 'Sua carteira esta ${investmentsPnL >= 0 ? 'em valorizacao' : 'em queda'} de ${investmentsPnL.abs().toStringAsFixed(2)}.';

      _processedSummary = [
        trendText,
        'Saldo atual: ${balance.toStringAsFixed(2)}.',
        if (topCategory != null) 'Maior foco de gasto: $topCategory.',
        investText,
      ].join(' ');
      _lastSummaryAt = DateTime.now();
    } finally {
      _processingSummary = false;
      notifyListeners();
    }
  }

  String _buildQuickSummary() {
    final income = monthlyIncome;
    final expense = monthlyExpenses;
    final delta = income - expense;
    final balanceText = balance >= 0 ? 'saldo positivo' : 'saldo negativo';

    final trend = delta >= 0
        ? 'Seu fluxo do mes esta positivo.'
        : 'Seu fluxo do mes esta pressionado.';

    final investmentText = totalInvested <= 0
        ? 'Sem carteira cadastrada.'
        : 'Carteira ${investmentsPnL >= 0 ? 'em ganho' : 'em queda'} de ${investmentsPnL.abs().toStringAsFixed(2)}.';

    return '$trend Atualmente voce esta com $balanceText. $investmentText';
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

  void _onSourceUpdated() {
    notifyListeners();
  }

  @override
  void dispose() {
    _taskProvider?.removeListener(_onSourceUpdated);
    _financeProvider?.removeListener(_onSourceUpdated);
    _investmentProvider?.removeListener(_onSourceUpdated);
    super.dispose();
  }
}
