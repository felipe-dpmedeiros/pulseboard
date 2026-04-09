import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../database/transaction_dao.dart';
import '../models/budget.dart';
import '../models/recurring_rule.dart';
import '../models/transaction.dart';
import '../models/transaction_draft.dart';

class FinanceProvider extends ChangeNotifier {
  FinanceProvider({TransactionDao? transactionDao})
      : _transactionDao = transactionDao ?? const TransactionDao();

  final TransactionDao _transactionDao;
  final Uuid _uuid = const Uuid();

  List<Transaction> _transactions = <Transaction>[];
  List<Budget> _budgets = <Budget>[];
  double _currentBalance = 0;
  double _monthlyIncome = 0;
  double _monthlyExpenses = 0;
  Map<FinanceCategory, double> _expensesByCategory = {
    for (final category in FinanceCategory.values) category: 0,
  };
  List<Transaction> _recentTransactions = <Transaction>[];
  List<MonthlySummary> _last6Months = <MonthlySummary>[];

  List<Transaction> get transactions => List.unmodifiable(_transactions);
  List<Budget> get budgets => List.unmodifiable(_budgets);

  Future<void> loadData() async {
    await _materializeDueRecurringRules();
    _transactions = await _transactionDao.getAllTransactions();
    _budgets = await _transactionDao.getBudgets();
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  double get currentBalance => _currentBalance;

  double get monthlyIncome => _monthlyIncome;

  double get monthlyExpenses => _monthlyExpenses;

  Map<FinanceCategory, double> get expensesByCategory =>
      Map<FinanceCategory, double>.unmodifiable(_expensesByCategory);

  List<Transaction> get recentTransactions =>
      List<Transaction>.unmodifiable(_recentTransactions);

  List<MonthlySummary> get last6Months =>
      List<MonthlySummary>.unmodifiable(_last6Months);

  Future<void> addTransaction(
    Transaction transaction, {
    bool notify = true,
  }) async {
    await _transactionDao.insertTransaction(transaction);
    _transactions = [transaction, ..._transactions]
      ..sort((a, b) => b.date.compareTo(a.date));
    _recomputeDerivedMetrics();
    if (notify) {
      notifyListeners();
    }
  }

  Future<void> addTransactionDraft(
    TransactionDraft draft, {
    String? externalHashOverride,
    bool notify = true,
  }) async {
    if (draft.hasInstallments && draft.isRecurring) {
      return;
    }

    if (draft.isRecurring &&
        draft.recurrenceInterval != RecurrenceInterval.none) {
      await _addRecurringDraft(
        draft,
        externalHashOverride: externalHashOverride,
        notify: notify,
      );
      return;
    }

    final transactionsToInsert = draft.hasInstallments
        ? _generateInstallments(
            draft,
            externalHashOverride: externalHashOverride,
          )
        : [
            _buildTransactionFromDraft(
              draft,
              date: draft.date,
              externalHash: externalHashOverride,
            ),
          ];

    if (transactionsToInsert.isEmpty) {
      return;
    }

    await _transactionDao.insertTransactions(transactionsToInsert);
    _transactions = [...transactionsToInsert, ..._transactions]
      ..sort((a, b) => b.date.compareTo(a.date));
    _recomputeDerivedMetrics();

    if (notify) {
      notifyListeners();
    }
  }

  Future<void> _addRecurringDraft(
    TransactionDraft draft, {
    String? externalHashOverride,
    bool notify = true,
  }) async {
    final now = DateTime.now();
    final groupId = _uuid.v4();

    final firstOccurrence = _buildTransactionFromDraft(
      draft,
      date: draft.date,
      recurrenceGroupId: groupId,
      externalHash: externalHashOverride ??
          _buildRecurringOccurrenceHash(groupId, draft.date),
    );

    final recurringRule = RecurringRule(
      id: groupId,
      title: draft.title,
      amount: draft.amount,
      type: draft.type,
      category: draft.category,
      intervalType: draft.recurrenceInterval,
      startDate: draft.date,
      dayOfMonth: draft.recurrenceInterval == RecurrenceInterval.monthly
          ? draft.date.day
          : null,
      active: true,
      nextRunAt: _shiftDate(
        draft.date,
        draft.recurrenceInterval,
        1,
        preferredDayOfMonth:
            draft.recurrenceInterval == RecurrenceInterval.monthly
                ? draft.date.day
                : null,
      ),
      source: draft.sourceType.name,
      createdAt: now,
      updatedAt: now,
    );

    await _transactionDao.insertTransaction(firstOccurrence);
    await _transactionDao.upsertRecurringRule(recurringRule);
    await _materializeDueRecurringRules();

    _transactions = await _transactionDao.getAllTransactions();
    _recomputeDerivedMetrics();
    if (notify) {
      notifyListeners();
    }
  }

  Future<void> deleteTransaction(String id) async {
    await _transactionDao.deleteTransaction(id);
    _transactions.removeWhere((tx) => tx.id == id);
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Future<void> setBudget(Budget budget) async {
    await _transactionDao.upsertBudget(budget);

    final index =
        _budgets.indexWhere((item) => item.category == budget.category);
    if (index == -1) {
      _budgets = [..._budgets, budget];
    } else {
      _budgets[index] = budget;
    }

    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Budget? budgetFor(FinanceCategory category) {
    for (final budget in _budgets) {
      if (budget.category == category) {
        return budget;
      }
    }
    return null;
  }

  double spentForCategory(FinanceCategory category) {
    return _expensesByCategory[category] ?? 0;
  }

  Future<void> clearAllTransactions() async {
    await _transactionDao.clearTransactions();
    _transactions = <Transaction>[];
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Future<void> addInvestmentContribution({
    required String ticker,
    required double amount,
    DateTime? date,
  }) async {
    await addTransaction(
      Transaction(
        id: _uuid.v4(),
        title: 'Aporte ${ticker.toUpperCase()}',
        amount: amount,
        type: TransactionType.expense,
        category: FinanceCategory.other,
        date: date ?? DateTime.now(),
        createdAt: DateTime.now(),
        sourceType: TransactionSourceType.investment,
        sourceRef: ticker.toUpperCase(),
        isInvestment: true,
        investmentAssetId: ticker.toUpperCase(),
      ),
    );
  }

  Future<void> _materializeDueRecurringRules() async {
    final now = DateTime.now();
    final dueRules = await _transactionDao.getDueRecurringRules(now);
    if (dueRules.isEmpty) {
      return;
    }

    final dueOccurrences = <_DueOccurrence>[];
    final dueHashes = <String>{};
    final generated = <Transaction>[];
    final updatedRules = <RecurringRule>[];

    for (final rule in dueRules) {
      var cursor = rule.nextRunAt;
      var updatedRule = rule;
      var safetyCounter = 0;

      while (
          !cursor.isAfter(now) && updatedRule.active && safetyCounter < 240) {
        final hash = _buildRecurringOccurrenceHash(updatedRule.id, cursor);
        dueOccurrences.add(
          _DueOccurrence(rule: updatedRule, date: cursor, hash: hash),
        );
        dueHashes.add(hash);

        final nextRun = _shiftDate(
          cursor,
          updatedRule.intervalType,
          1,
          preferredDayOfMonth: updatedRule.dayOfMonth,
        );

        final reachedEnd = updatedRule.endDate != null &&
            nextRun.isAfter(updatedRule.endDate!);

        updatedRule = updatedRule.copyWith(
          nextRunAt: nextRun,
          active: reachedEnd ? false : updatedRule.active,
          updatedAt: now,
        );

        cursor = nextRun;
        safetyCounter++;
      }

      updatedRules.add(updatedRule);
    }

    final existingByHash =
        await _transactionDao.findExistingTransactionIdsByExternalHashes(
      dueHashes,
    );

    for (final occurrence in dueOccurrences) {
      if (existingByHash.containsKey(occurrence.hash)) {
        continue;
      }

      generated.add(
        _buildTransactionFromRecurringRule(
          rule: occurrence.rule,
          date: occurrence.date,
          externalHash: occurrence.hash,
        ),
      );
    }

    if (generated.isNotEmpty) {
      await _transactionDao.insertTransactions(generated);
    }
    await _transactionDao.upsertRecurringRules(updatedRules);
  }

  void _recomputeDerivedMetrics() {
    final now = DateTime.now();
    var incomeTotal = 0.0;
    var expenseTotal = 0.0;
    var monthIncome = 0.0;
    var monthExpense = 0.0;
    final monthlyTotals = <int, _MonthlyTotals>{};

    final monthByCategory = <FinanceCategory, double>{
      for (final category in FinanceCategory.values) category: 0,
    };

    for (final tx in _transactions) {
      if (tx.type == TransactionType.income) {
        incomeTotal += tx.amount;
      } else {
        expenseTotal += tx.amount;
      }

      final monthKey = tx.date.year * 100 + tx.date.month;
      final bucket = monthlyTotals.putIfAbsent(monthKey, _MonthlyTotals.new);
      if (tx.type == TransactionType.income) {
        bucket.income += tx.amount;
      } else {
        bucket.expense += tx.amount;
      }

      if (tx.date.year == now.year && tx.date.month == now.month) {
        if (tx.type == TransactionType.income) {
          monthIncome += tx.amount;
        } else {
          monthExpense += tx.amount;
          monthByCategory[tx.category] =
              (monthByCategory[tx.category] ?? 0) + tx.amount;
        }
      }
    }

    _currentBalance = incomeTotal - expenseTotal;
    _monthlyIncome = monthIncome;
    _monthlyExpenses = monthExpense;
    _expensesByCategory = monthByCategory;

    _recentTransactions = _transactions.take(3).toList(growable: false);

    final summaries = <MonthlySummary>[];
    for (var i = 5; i >= 0; i--) {
      final month = DateTime(now.year, now.month - i, 1);
      final key = month.year * 100 + month.month;
      final bucket = monthlyTotals[key];
      final summaryIncome = bucket?.income ?? 0;
      final summaryExpense = bucket?.expense ?? 0;

      summaries.add(
        MonthlySummary(
          month: month,
          income: summaryIncome,
          expense: summaryExpense,
        ),
      );
    }

    _last6Months = summaries;
  }

  List<Transaction> _generateInstallments(
    TransactionDraft draft, {
    String? externalHashOverride,
  }) {
    final total = draft.installmentTotal <= 1 ? 1 : draft.installmentTotal;
    final parentId = _uuid.v4();
    final items = <Transaction>[];

    for (var i = 0; i < total; i++) {
      final date = _shiftDate(
        draft.date,
        RecurrenceInterval.monthly,
        i,
      );

      items.add(
        _buildTransactionFromDraft(
          draft,
          date: date,
          titleOverride: '${draft.title} (${i + 1}/$total)',
          installmentIndex: i + 1,
          installmentTotal: total,
          parentTransactionId: parentId,
          recurrenceGroupId: parentId,
          externalHash: externalHashOverride == null
              ? null
              : '$externalHashOverride-${i + 1}of$total',
        ),
      );
    }

    return items;
  }

  DateTime _shiftDate(
    DateTime base,
    RecurrenceInterval interval,
    int step, {
    int? preferredDayOfMonth,
  }) {
    switch (interval) {
      case RecurrenceInterval.weekly:
        return base.add(Duration(days: step * 7));
      case RecurrenceInterval.monthly:
        final monthStart = DateTime(base.year, base.month + step, 1);
        final targetDay = preferredDayOfMonth ?? base.day;
        final maxDay = DateTime(monthStart.year, monthStart.month + 1, 0).day;
        final normalizedDay =
            targetDay < 1 ? 1 : (targetDay > maxDay ? maxDay : targetDay);
        return DateTime(monthStart.year, monthStart.month, normalizedDay);
      case RecurrenceInterval.yearly:
        final targetYear = base.year + step;
        final targetDay = preferredDayOfMonth ?? base.day;
        final maxDay = DateTime(targetYear, base.month + 1, 0).day;
        final normalizedDay =
            targetDay < 1 ? 1 : (targetDay > maxDay ? maxDay : targetDay);
        return DateTime(targetYear, base.month, normalizedDay);
      case RecurrenceInterval.none:
        return base;
    }
  }

  String _buildRecurringOccurrenceHash(String ruleId, DateTime date) {
    final yyyy = date.year.toString().padLeft(4, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    return 'rec:$ruleId:$yyyy$mm$dd';
  }

  Transaction _buildTransactionFromRecurringRule({
    required RecurringRule rule,
    required DateTime date,
    required String externalHash,
  }) {
    return Transaction(
      id: _uuid.v4(),
      title: rule.title,
      amount: rule.amount,
      type: rule.type,
      category: rule.category,
      date: date,
      createdAt: DateTime.now(),
      sourceType: TransactionSourceType.recurringGenerator,
      sourceRef: rule.id,
      isRecurring: true,
      recurrenceInterval: rule.intervalType,
      recurrenceGroupId: rule.id,
      externalHash: externalHash,
    );
  }

  Transaction _buildTransactionFromDraft(
    TransactionDraft draft, {
    required DateTime date,
    String? titleOverride,
    int? installmentIndex,
    int? installmentTotal,
    String? parentTransactionId,
    String? recurrenceGroupId,
    String? externalHash,
  }) {
    return Transaction(
      id: _uuid.v4(),
      title: titleOverride ?? draft.title,
      amount: draft.amount,
      type: draft.type,
      category: draft.category,
      date: date,
      createdAt: DateTime.now(),
      sourceType: draft.sourceType,
      sourceRef: draft.sourceRef,
      confidenceScore: draft.confidenceScore,
      rawDescription: draft.rawDescription,
      isRecurring: draft.isRecurring,
      recurrenceInterval: draft.recurrenceInterval,
      recurrenceGroupId: recurrenceGroupId,
      installmentIndex: installmentIndex,
      installmentTotal: installmentTotal,
      parentTransactionId: parentTransactionId,
      externalHash: externalHash,
    );
  }
}

class _DueOccurrence {
  const _DueOccurrence({
    required this.rule,
    required this.date,
    required this.hash,
  });

  final RecurringRule rule;
  final DateTime date;
  final String hash;
}

class _MonthlyTotals {
  double income = 0;
  double expense = 0;
}
