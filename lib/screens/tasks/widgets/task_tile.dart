import 'package:flutter/material.dart';

import '../../../models/task.dart';
import '../../../utils/date_formatter.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onTap,
    required this.onDismissed,
  });

  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dueDateLabel = task.dueDate != null
        ? DateFormatter.withTime(task.dueDate!)
        : 'Sem prazo';

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Semantics(
          label: 'Excluir tarefa',
          child: Icon(
            Icons.delete_outline,
            color: theme.colorScheme.onErrorContainer,
          ),
        ),
      ),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        child: ListTile(
          onTap: onTap,
          leading: Semantics(
            label: 'Marcar tarefa como concluida',
            child: Checkbox.adaptive(
              value: task.isCompleted,
              onChanged: (_) => onToggle(),
            ),
          ),
          title: Hero(
            tag: 'task-title-${task.id}',
            child: Material(
              color: Colors.transparent,
              child: Text(
                task.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  decoration:
                      task.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Text(
                  dueDateLabel,
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(width: 8),
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _priorityColor(theme, task.priority),
                  label: Text(_priorityLabel(task.priority)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _priorityLabel(Priority priority) {
    switch (priority) {
      case Priority.low:
        return 'Baixa';
      case Priority.medium:
        return 'Media';
      case Priority.high:
        return 'Alta';
    }
  }

  Color _priorityColor(ThemeData theme, Priority priority) {
    switch (priority) {
      case Priority.low:
        return theme.colorScheme.tertiaryContainer;
      case Priority.medium:
        return theme.colorScheme.secondaryContainer;
      case Priority.high:
        return theme.colorScheme.errorContainer;
    }
  }
}
