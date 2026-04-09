import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class ProductivityRingCard extends StatelessWidget {
  const ProductivityRingCard({
    super.key,
    required this.percent,
    required this.completed,
    required this.pending,
  });

  final double percent;
  final int completed;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safePercent = percent.clamp(0.0, 100.0).toDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Produtividade', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 36,
                      startDegreeOffset: -90,
                      sections: [
                        PieChartSectionData(
                          color: theme.colorScheme.primary,
                          value: safePercent,
                          radius: 14,
                          title: '',
                        ),
                        PieChartSectionData(
                          color: theme.colorScheme.surfaceContainerHighest,
                          value: 100 - safePercent,
                          radius: 12,
                          title: '',
                        ),
                      ],
                    ),
                    duration: const Duration(milliseconds: 1000),
                    curve: Curves.easeOutCubic,
                  ),
                  Text(
                    '${safePercent.toStringAsFixed(0)}%',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$completed concluidas • $pending pendentes',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
