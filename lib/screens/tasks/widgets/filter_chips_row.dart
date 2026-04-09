import 'package:flutter/material.dart';

import '../../../models/task.dart';

class FilterChipsRow extends StatelessWidget {
  const FilterChipsRow({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final TaskFilter selected;
  final ValueChanged<TaskFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in TaskFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(_label(filter)),
                selected: selected == filter,
                onSelected: (_) => onSelected(filter),
              ),
            ),
        ],
      ),
    );
  }

  String _label(TaskFilter filter) {
    switch (filter) {
      case TaskFilter.all:
        return 'Todas';
      case TaskFilter.today:
        return 'Hoje';
      case TaskFilter.pending:
        return 'Pendentes';
      case TaskFilter.completed:
        return 'Concluidas';
      case TaskFilter.highPriority:
        return 'Alta Prioridade';
    }
  }
}
