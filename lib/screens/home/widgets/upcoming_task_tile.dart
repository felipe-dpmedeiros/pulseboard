import 'package:flutter/material.dart';

import '../../../models/task.dart';
import '../../../utils/date_formatter.dart';

class UpcomingTaskTile extends StatelessWidget {
  const UpcomingTaskTile({
    super.key,
    required this.task,
    required this.onTap,
  });

  final Task task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Text(
          task.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(task.dueDate != null
            ? DateFormatter.relativeLabel(task.dueDate!)
            : 'Sem data de entrega'),
        trailing: Chip(
          label: Text(_priorityLabel(task.priority)),
          visualDensity: VisualDensity.compact,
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
}
