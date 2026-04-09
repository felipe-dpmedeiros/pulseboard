import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../models/transaction.dart';

class CategoryPieChart extends StatefulWidget {
  const CategoryPieChart({
    super.key,
    required this.values,
  });

  final Map<FinanceCategory, double> values;

  @override
  State<CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<CategoryPieChart> {
  int _selected = -1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data =
        widget.values.entries.where((entry) => entry.value > 0).toList();

    if (data.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Sem despesas categorizadas este mes.',
              style: theme.textTheme.bodyMedium),
        ),
      );
    }

    final total = data.fold<double>(0, (sum, entry) => sum + entry.value);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Gastos por categoria', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 40,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      if (!event.isInterestedForInteractions ||
                          response?.touchedSection == null) {
                        setState(() => _selected = -1);
                        return;
                      }
                      setState(() {
                        _selected =
                            response!.touchedSection!.touchedSectionIndex;
                      });
                    },
                  ),
                  sections: [
                    for (var i = 0; i < data.length; i++)
                      PieChartSectionData(
                        value: data[i].value,
                        title:
                            '${((data[i].value / total) * 100).toStringAsFixed(0)}%',
                        radius: _selected == i ? 68 : 58,
                        color: _colorFor(theme, i),
                        titleStyle: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                duration: const Duration(milliseconds: 850),
                curve: Curves.easeOutCubic,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (var i = 0; i < data.length; i++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _colorFor(theme, i),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(_label(data[i].key)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _colorFor(ThemeData theme, int index) {
    final palette = [
      theme.colorScheme.primary,
      theme.colorScheme.secondary,
      theme.colorScheme.tertiary,
      theme.colorScheme.error,
      theme.colorScheme.primaryContainer,
      theme.colorScheme.secondaryContainer,
      theme.colorScheme.tertiaryContainer,
    ];
    return palette[index % palette.length];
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
