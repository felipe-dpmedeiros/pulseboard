import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/task_provider.dart';
import 'settings_screen.dart';
import 'widgets/weekly_report_card.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.watch<TaskProvider>();
    final financeProvider = context.watch<FinanceProvider>();
    final settings = context.watch<SettingsProvider>().settings;

    final weeklyCompleted = _completedThisWeek(taskProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mais'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tudo em um lugar',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Use Configuracoes para ativar IA, definir senha de entrada e ajustar como o app funciona para voce.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Configuracoes do aplicativo'),
                  subtitle:
                      const Text('IA local, seguranca, notificacoes e dados'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  secondary: const Icon(Icons.smart_toy_outlined),
                  title: const Text('Funcoes de IA'),
                  subtitle: const Text(
                      'Ative para usar assistente e recursos locais'),
                  value: settings.aiFeaturesEnabled,
                  onChanged: (value) {
                    context
                        .read<SettingsProvider>()
                        .setAiFeaturesEnabled(value);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Senha de entrada'),
                  subtitle: Text(
                    settings.appLockEnabled
                        ? 'Ativada para proteger o acesso ao app'
                        : 'Desativada',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          WeeklyReportCard(
            completedTasks: weeklyCompleted,
            productivity: taskProvider.productivityPercent,
            totalSpent: financeProvider.monthlyExpenses,
            dailyCompleted: _dailyCompleted(taskProvider),
          ),
        ],
      ),
    );
  }

  int _completedThisWeek(TaskProvider taskProvider) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final end = start.add(const Duration(days: 7));

    return taskProvider.tasks.where((task) {
      if (!task.isCompleted || task.dueDate == null) {
        return false;
      }
      return task.dueDate!.isAfter(start) && task.dueDate!.isBefore(end);
    }).length;
  }

  List<int> _dailyCompleted(TaskProvider taskProvider) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));

    return List<int>.generate(7, (index) {
      final day = monday.add(Duration(days: index));
      return taskProvider.tasks.where((task) {
        if (!task.isCompleted || task.dueDate == null) {
          return false;
        }
        final due = task.dueDate!;
        return due.year == day.year &&
            due.month == day.month &&
            due.day == day.day;
      }).length;
    });
  }
}
