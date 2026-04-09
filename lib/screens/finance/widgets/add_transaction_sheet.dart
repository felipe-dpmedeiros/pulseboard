import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/transaction.dart';
import '../../../models/transaction_draft.dart';
import '../../../providers/settings_provider.dart';

typedef AddTransactionCallback = Future<void> Function(TransactionDraft draft);

class AddTransactionSheet extends StatefulWidget {
  const AddTransactionSheet({
    super.key,
    required this.onAdd,
  });

  final AddTransactionCallback onAdd;

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _installmentController = TextEditingController(text: '2');

  TransactionType _type = TransactionType.expense;
  FinanceCategory _category = FinanceCategory.food;
  DateTime _selectedDate = DateTime.now();
  bool _isRecurring = false;
  RecurrenceInterval _recurrenceInterval = RecurrenceInterval.monthly;
  bool _isInstallment = false;

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _installmentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final settings = context.watch<SettingsProvider>().settings;
    final monthlyRecurringDay =
        (_category == FinanceCategory.salary || _type == TransactionType.income)
            ? settings.salaryDay
            : settings.expenseDay;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('Nova transacao',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.income,
                  icon: Icon(Icons.south_west),
                  label: Text('Receita'),
                ),
                ButtonSegment(
                  value: TransactionType.expense,
                  icon: Icon(Icons.north_east),
                  label: Text('Despesa'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) {
                setState(() => _type = selection.first);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Valor',
                prefixText: 'R\$ ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(labelText: 'Descricao'),
            ),
            const SizedBox(height: 12),
            Text('Categoria', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in FinanceCategory.values)
                  ChoiceChip(
                    label: Text(_label(category)),
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Despesa/receita recorrente'),
              subtitle: const Text(
                'Cria uma regra recorrente e gera novos lancamentos somente no vencimento.',
              ),
              value: _isRecurring,
              onChanged: (value) {
                setState(() {
                  _isRecurring = value;
                  if (value) {
                    _isInstallment = false;
                  }
                });
              },
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 180),
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SegmentedButton<RecurrenceInterval>(
                      segments: const [
                        ButtonSegment(
                          value: RecurrenceInterval.weekly,
                          label: Text('Semanal'),
                        ),
                        ButtonSegment(
                          value: RecurrenceInterval.monthly,
                          label: Text('Mensal'),
                        ),
                        ButtonSegment(
                          value: RecurrenceInterval.yearly,
                          label: Text('Anual'),
                        ),
                      ],
                      selected: {_recurrenceInterval},
                      onSelectionChanged: (selection) {
                        setState(() => _recurrenceInterval = selection.first);
                      },
                    ),
                    if (_recurrenceInterval == RecurrenceInterval.monthly) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Dia automatico para esta recorrencia: $monthlyRecurringDay',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              crossFadeState: _isRecurring
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Compra parcelada'),
              subtitle: const Text('Cria parcelas mensais automaticamente'),
              value: _isInstallment,
              onChanged: (value) {
                setState(() {
                  _isInstallment = value;
                  if (value) {
                    _isRecurring = false;
                  }
                });
              },
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 180),
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: _installmentController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantidade de parcelas',
                    hintText: 'Ex: 10',
                  ),
                ),
              ),
              crossFadeState: _isInstallment
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: const Text('Adicionar'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (result != null && mounted) {
      setState(() => _selectedDate = result);
    }
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    final title = _descriptionController.text.trim();

    if (amount == null || amount <= 0 || title.isEmpty) {
      return;
    }

    final installments = _isInstallment
        ? int.tryParse(_installmentController.text.trim()) ?? 1
        : 1;
    if (_isInstallment && installments < 2) {
      return;
    }

    final draftDate = _resolveDraftDate();

    final draft = TransactionDraft(
      title: title,
      amount: amount,
      type: _type,
      category: _category,
      date: draftDate,
      isRecurring: _isRecurring,
      recurrenceInterval:
          _isRecurring ? _recurrenceInterval : RecurrenceInterval.none,
      installmentTotal: installments,
      sourceType: TransactionSourceType.manual,
    );

    await widget.onAdd(draft);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  DateTime _resolveDraftDate() {
    if (!_isRecurring || _recurrenceInterval != RecurrenceInterval.monthly) {
      return _selectedDate;
    }

    final settings = context.read<SettingsProvider>().settings;
    if (_category == FinanceCategory.salary ||
        _type == TransactionType.income) {
      return _applyDayOfMonth(_selectedDate, settings.salaryDay);
    }

    if (_type == TransactionType.expense) {
      return _applyDayOfMonth(_selectedDate, settings.expenseDay);
    }

    return _selectedDate;
  }

  DateTime _applyDayOfMonth(DateTime base, int desiredDay) {
    final maxDay = DateTime(base.year, base.month + 1, 0).day;
    final normalizedDay =
        desiredDay < 1 ? 1 : (desiredDay > maxDay ? maxDay : desiredDay);
    return DateTime(base.year, base.month, normalizedDay);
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
