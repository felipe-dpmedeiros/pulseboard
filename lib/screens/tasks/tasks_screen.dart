import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/task.dart';
import '../../providers/task_provider.dart';
import 'task_detail_screen.dart';
import 'widgets/create_task_sheet.dart';
import 'widgets/filter_chips_row.dart';
import 'widgets/task_tile.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  final List<Task> _visibleTasks = <Task>[];

  TaskProvider? _provider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<TaskProvider>();

    if (!identical(_provider, provider)) {
      _provider?.removeListener(_onProviderChanged);
      _provider = provider;
      _provider?.addListener(_onProviderChanged);
      _syncWithProvider(initial: true);
    }
  }

  @override
  void dispose() {
    _provider?.removeListener(_onProviderChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<TaskProvider>();
    final currentFilter =
        context.select<TaskProvider, TaskFilter>((p) => p.currentFilter);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const SliverAppBar.large(
            pinned: true,
            title: Text('My Tasks'),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: FilterChipsRow(
                selected: currentFilter,
                onSelected: (filter) {
                  provider.setFilter(filter);
                  _syncWithProvider();
                },
              ),
            ),
          ),
          if (_visibleTasks.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyTasksState(onCreateTask: _openCreateTaskSheet),
            )
          else
            SliverFillRemaining(
              child: AnimatedList(
                key: _listKey,
                initialItemCount: _visibleTasks.length,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                itemBuilder: (context, index, animation) {
                  final task = _visibleTasks[index];
                  return SlideTransition(
                    position: animation.drive(
                      Tween(begin: const Offset(0.2, 0), end: Offset.zero)
                          .chain(
                        CurveTween(curve: Curves.easeOutCubic),
                      ),
                    ),
                    child: TaskTile(
                      task: task,
                      onToggle: () => provider.toggleTask(task.id),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TaskDetailScreen(taskId: task.id),
                          ),
                        );
                      },
                      onDismissed: () => _deleteWithUndo(task),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
      floatingActionButton: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: FloatingActionButton.extended(
          key: ValueKey(currentFilter),
          onPressed: _openCreateTaskSheet,
          icon: const Icon(Icons.add),
          label: const Text('Nova Tarefa'),
        ),
      ),
    );
  }

  void _onProviderChanged() {
    _syncWithProvider();
  }

  void _syncWithProvider({bool initial = false}) {
    final provider = _provider;
    if (provider == null) {
      return;
    }

    final target = provider.filteredTasks;
    final targetIds = target.map((task) => task.id).toSet();

    if (initial && _visibleTasks.isEmpty) {
      _visibleTasks.addAll(target);
      setState(() {});
      return;
    }

    for (var i = _visibleTasks.length - 1; i >= 0; i--) {
      final current = _visibleTasks[i];
      final shouldKeep = targetIds.contains(current.id);
      if (!shouldKeep) {
        final removed = _visibleTasks.removeAt(i);
        _listKey.currentState?.removeItem(
          i,
          (context, animation) => SlideTransition(
            position: animation.drive(
              Tween(begin: Offset.zero, end: const Offset(0.2, 0)),
            ),
            child: TaskTile(
              task: removed,
              onToggle: () {},
              onTap: () {},
              onDismissed: () {},
            ),
          ),
          duration: const Duration(milliseconds: 200),
        );
      }
    }

    for (var i = 0; i < target.length; i++) {
      final item = target[i];
      if (i < _visibleTasks.length && _visibleTasks[i].id == item.id) {
        _visibleTasks[i] = item;
        continue;
      }

      final existing = _visibleTasks.indexWhere((task) => task.id == item.id);
      if (existing == -1) {
        _visibleTasks.insert(i, item);
        _listKey.currentState
            ?.insertItem(i, duration: const Duration(milliseconds: 240));
      } else {
        _visibleTasks[existing] = item;
      }
    }

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _deleteWithUndo(Task task) async {
    final provider = context.read<TaskProvider>();
    await provider.deleteTask(task.id);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" removida.'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () => provider.addTask(task),
        ),
      ),
    );
  }

  Future<void> _openCreateTaskSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) {
        return CreateTaskSheet(
          onCreate: (task) => context.read<TaskProvider>().addTask(task),
        );
      },
    );
  }
}

class _EmptyTasksState extends StatelessWidget {
  const _EmptyTasksState({required this.onCreateTask});

  final VoidCallback onCreateTask;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            label: 'Estado vazio de tarefas',
            child: Icon(
              Icons.task_alt,
              size: 88,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Comece seu dia criando sua primeira tarefa!',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onCreateTask,
            icon: const Icon(Icons.add),
            label: const Text('Criar Tarefa'),
          ),
        ],
      ),
    );
  }
}
