import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/dashboard_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/task_provider.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/date_formatter.dart';
import '../finance/transaction_detail_screen.dart';
import '../finance/finance_screen.dart';
import '../finance/widgets/add_transaction_sheet.dart';
import '../tasks/task_detail_screen.dart';
import '../tasks/tasks_screen.dart';
import '../tasks/widgets/create_task_sheet.dart';
import 'widgets/balance_summary_card.dart';
import 'widgets/category_bar_chart.dart';
import 'widgets/greeting_header.dart';
import 'widgets/productivity_ring_card.dart';
import 'widgets/quick_actions_row.dart';
import 'widgets/recent_transaction_tile.dart';
import 'widgets/unified_stat_card.dart';
import 'widgets/upcoming_task_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _ambientController;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final greeting = _greetingForHour(DateTime.now().hour);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 1000;
    final maxContentWidth = isWide ? 1600.0 : 920.0;

    final children = isWide
        ? _buildWideChildren(context, dashboard, greeting)
        : _buildCompactChildren(context, dashboard, greeting);

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _buildAnimatedBackdrop()),
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxContentWidth),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isWide ? 24 : 16,
                          8,
                          isWide ? 24 : 16,
                          120,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: children,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCompactChildren(
    BuildContext context,
    DashboardProvider dashboard,
    String greeting,
  ) {
    return [
      _animated(
        index: 0,
        child: GreetingHeader(
          greeting: '$greeting, Felipe',
          dateText: DateFormatter.full(DateTime.now()),
          onNotificationsTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Sem novas notificacoes.')),
            );
          },
        ),
      ),
      const SizedBox(height: 16),
      _animated(
          index: 1, child: _buildFinancialSummaryCard(context, dashboard)),
      const SizedBox(height: 16),
      _animated(
        index: 2,
        child: _buildStatsGrid(dashboard, childAspectRatio: 1.25),
      ),
      const SizedBox(height: 22),
      _animated(index: 3, child: const _SectionHeader(title: 'Produtividade')),
      const SizedBox(height: 10),
      _animated(
        index: 4,
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: ProductivityRingCard(
                percent: dashboard.productivity,
                completed: dashboard.completedTasks,
                pending: dashboard.pendingTasks,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: SizedBox(
                height: 220,
                child: UnifiedStatCard(
                  label: 'Pendentes',
                  value: dashboard.pendingTasks.toDouble(),
                  icon: Icons.hourglass_top_outlined,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _animated(
        index: 5,
        child: _SectionHeader(
          title: 'Proximas Tarefas',
          actionLabel: 'Ver',
          onActionTap: () => _openTasksPage(context),
        ),
      ),
      const SizedBox(height: 10),
      ..._buildUpcomingTaskWidgets(context, dashboard, 5),
      const SizedBox(height: 18),
      _animated(index: 10, child: const _SectionHeader(title: 'Financas')),
      const SizedBox(height: 10),
      _animated(
        index: 11,
        child: Row(
          children: [
            Expanded(
              child: BalanceSummaryCard(
                title: 'Saldo',
                amount: dashboard.balance,
                trendLabel:
                    'Receitas: ${CurrencyFormatter.format(dashboard.monthlyIncome)}',
                icon: Icons.trending_up,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: BalanceSummaryCard(
                title: 'Gastos',
                amount: dashboard.monthlyExpenses,
                trendLabel: 'Mes atual',
                icon: Icons.trending_down,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _animated(
        index: 12,
        child: _SectionHeader(
          title: 'Ultimas Transacoes',
          actionLabel: 'Ver',
          onActionTap: () => _openFinancePage(context),
        ),
      ),
      const SizedBox(height: 10),
      ..._buildRecentTransactionWidgets(context, dashboard, 12),
      const SizedBox(height: 18),
      _animated(
          index: 17,
          child: const _SectionHeader(title: 'Gastos por Categoria')),
      const SizedBox(height: 10),
      _animated(
        index: 18,
        child: CategoryBarChart(values: dashboard.categoryExpenses),
      ),
      const SizedBox(height: 18),
      _animated(
        index: 19,
        child: QuickActionsRow(
          onCreateTask: _openTaskSheet,
          onCreateTransaction: _openTransactionSheet,
        ),
      ),
    ];
  }

  List<Widget> _buildWideChildren(
    BuildContext context,
    DashboardProvider dashboard,
    String greeting,
  ) {
    return [
      _animated(
        index: 0,
        child: GreetingHeader(
          greeting: '$greeting, Felipe',
          dateText: DateFormatter.full(DateTime.now()),
          onNotificationsTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Sem novas notificacoes.')),
            );
          },
        ),
      ),
      const SizedBox(height: 20),
      _animated(
          index: 1, child: _buildFinancialSummaryCard(context, dashboard)),
      const SizedBox(height: 20),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _animated(
                  index: 2,
                  child: _buildStatsGrid(dashboard, childAspectRatio: 1.8),
                ),
                const SizedBox(height: 24),
                _animated(
                    index: 3,
                    child: const _SectionHeader(title: 'Produtividade')),
                const SizedBox(height: 10),
                _animated(
                  index: 4,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: ProductivityRingCard(
                          percent: dashboard.productivity,
                          completed: dashboard.completedTasks,
                          pending: dashboard.pendingTasks,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: SizedBox(
                          height: 220,
                          child: UnifiedStatCard(
                            label: 'Pendentes',
                            value: dashboard.pendingTasks.toDouble(),
                            icon: Icons.hourglass_top_outlined,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _animated(
                  index: 5,
                  child: _SectionHeader(
                    title: 'Proximas Tarefas',
                    actionLabel: 'Ver',
                    onActionTap: () => _openTasksPage(context),
                  ),
                ),
                const SizedBox(height: 10),
                ..._buildUpcomingTaskWidgets(context, dashboard, 5),
                const SizedBox(height: 20),
                _animated(
                  index: 9,
                  child: QuickActionsRow(
                    onCreateTask: _openTaskSheet,
                    onCreateTransaction: _openTransactionSheet,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _animated(
                    index: 10, child: const _SectionHeader(title: 'Financas')),
                const SizedBox(height: 10),
                _animated(
                  index: 11,
                  child: Column(
                    children: [
                      BalanceSummaryCard(
                        title: 'Saldo',
                        amount: dashboard.balance,
                        trendLabel:
                            'Receitas: ${CurrencyFormatter.format(dashboard.monthlyIncome)}',
                        icon: Icons.trending_up,
                      ),
                      const SizedBox(height: 12),
                      BalanceSummaryCard(
                        title: 'Gastos',
                        amount: dashboard.monthlyExpenses,
                        trendLabel: 'Mes atual',
                        icon: Icons.trending_down,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _animated(
                  index: 12,
                  child: _SectionHeader(
                    title: 'Ultimas Transacoes',
                    actionLabel: 'Ver',
                    onActionTap: () => _openFinancePage(context),
                  ),
                ),
                const SizedBox(height: 10),
                ..._buildRecentTransactionWidgets(context, dashboard, 12),
                const SizedBox(height: 20),
                _animated(
                    index: 17,
                    child: const _SectionHeader(title: 'Gastos por Categoria')),
                const SizedBox(height: 10),
                _animated(
                  index: 18,
                  child: CategoryBarChart(values: dashboard.categoryExpenses),
                ),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  Widget _buildStatsGrid(
    DashboardProvider dashboard, {
    required double childAspectRatio,
  }) {
    return GridView.count(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: childAspectRatio,
      children: [
        UnifiedStatCard(
          label: 'Total Tasks',
          value: dashboard.totalTasks.toDouble(),
          icon: Icons.checklist_rtl,
        ),
        UnifiedStatCard(
          label: 'Completed',
          value: dashboard.completedTasks.toDouble(),
          icon: Icons.check_circle_outline,
        ),
        UnifiedStatCard(
          label: 'Saldo Atual',
          value: dashboard.balance,
          icon: Icons.account_balance_wallet_outlined,
          isCurrency: true,
        ),
        UnifiedStatCard(
          label: 'Gastos/mes',
          value: dashboard.monthlyExpenses,
          icon: Icons.trending_down,
          isCurrency: true,
        ),
      ],
    );
  }

  List<Widget> _buildUpcomingTaskWidgets(
    BuildContext context,
    DashboardProvider dashboard,
    int startIndex,
  ) {
    if (dashboard.upcomingTasks.isEmpty) {
      return [
        _animated(
          index: startIndex,
          child: const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sem tarefas proximas.'),
            ),
          ),
        ),
      ];
    }

    return [
      for (var i = 0; i < dashboard.upcomingTasks.length; i++)
        _animated(
          index: startIndex + i,
          child: UpcomingTaskTile(
            task: dashboard.upcomingTasks[i],
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      TaskDetailScreen(taskId: dashboard.upcomingTasks[i].id),
                ),
              );
            },
          ),
        ),
    ];
  }

  List<Widget> _buildRecentTransactionWidgets(
    BuildContext context,
    DashboardProvider dashboard,
    int startIndex,
  ) {
    if (dashboard.recentTransactions.isEmpty) {
      return [
        _animated(
          index: startIndex,
          child: const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sem transacoes recentes.'),
            ),
          ),
        ),
      ];
    }

    return [
      for (var i = 0; i < dashboard.recentTransactions.length; i++)
        _animated(
          index: startIndex + i,
          child: RecentTransactionTile(
            transaction: dashboard.recentTransactions[i],
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TransactionDetailScreen(
                      transaction: dashboard.recentTransactions[i]),
                ),
              );
            },
          ),
        ),
    ];
  }

  Widget _buildFinancialSummaryCard(
    BuildContext context,
    DashboardProvider dashboard,
  ) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Resumo financeiro',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: dashboard.processingSummary
                    ? null
                    : () async {
                        await dashboard.processFinancialSummary();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Resumo financeiro atualizado.'),
                            ),
                          );
                        }
                      },
                icon: dashboard.processingSummary
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: const Text('Processar resumo'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              dashboard.financialSummaryText,
              style: theme.textTheme.bodyMedium,
            ),
            if (dashboard.lastSummaryAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Atualizado em ${DateFormatter.withTime(dashboard.lastSummaryAt!)}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedBackdrop() {
    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ambientController,
          builder: (context, _) {
            final theme = Theme.of(context);
            final t = _ambientController.value;

            return Stack(
              children: [
                Positioned(
                  top: -120 + (t * 24),
                  right: -80 + (t * 36),
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  left: -70 + ((1 - t) * 28),
                  bottom: -140 + ((1 - t) * 42),
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      color:
                          theme.colorScheme.secondary.withValues(alpha: 0.07),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openTasksPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const TasksScreen(),
      ),
    );
  }

  void _openFinancePage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const FinanceScreen(),
      ),
    );
  }

  Widget _animated({required int index, required Widget child}) {
    final start = (index * 0.05).clamp(0.0, 0.9);
    final end = (start + 0.25).clamp(0.0, 1.0);
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  String _greetingForHour(int hour) {
    if (hour < 12) {
      return 'Bom dia';
    }
    if (hour < 18) {
      return 'Boa tarde';
    }
    return 'Boa noite';
  }

  Future<void> _openTaskSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => CreateTaskSheet(
        onCreate: (task) => context.read<TaskProvider>().addTask(task),
      ),
    );
  }

  Future<void> _openTransactionSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => AddTransactionSheet(
        onAdd: (draft) =>
            context.read<FinanceProvider>().addTransactionDraft(draft),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onActionTap,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onActionTap,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}
