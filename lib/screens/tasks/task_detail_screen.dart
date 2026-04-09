import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/task.dart';
import '../../providers/task_provider.dart';
import '../../utils/date_formatter.dart';
import 'widgets/subtask_list.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({
    super.key,
    required this.taskId,
  });

  final String taskId;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final task = provider.findById(widget.taskId);

    if (task == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detalhes da tarefa')),
        body: const Center(child: Text('Tarefa nao encontrada.')),
      );
    }

    final doneSubtasks = task.subtasks.where((item) => item.isDone).length;
    final progress =
        task.subtasks.isEmpty ? 0.0 : doneSubtasks / task.subtasks.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes da tarefa'),
        actions: [
          Tooltip(
            message: 'Editar tarefa',
            child: IconButton(
              onPressed: () => _editTask(context, task),
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
          Tooltip(
            message: 'Excluir tarefa',
            child: IconButton(
              onPressed: () async {
                await provider.deleteTask(task.id);
                if (!context.mounted) {
                  return;
                }
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Hero(
            tag: 'task-title-${task.id}',
            child: Material(
              color: Colors.transparent,
              child: Text(
                task.title,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (task.description != null && task.description!.isNotEmpty)
            Text(task.description!,
                style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(label: Text(_priorityLabel(task.priority))),
              Chip(label: Text(_categoryLabel(task.category))),
              Chip(
                label: Text(
                  task.dueDate != null
                      ? DateFormatter.withTime(task.dueDate!)
                      : 'Sem data',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Progresso das subtarefas',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 8),
          Text('${(progress * 100).toStringAsFixed(0)}% concluido'),
          const SizedBox(height: 20),
          Text('Subtarefas', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SubtaskList(
            items: task.subtasks,
            onToggle: (subtaskId) => provider.toggleSubtask(task.id, subtaskId),
            onAdd: (title) => provider.addSubtask(task.id, title),
          ),
        ],
      ),
    );
  }

  String _priorityLabel(Priority priority) {
    switch (priority) {
      case Priority.low:
        return 'Baixa prioridade';
      case Priority.medium:
        return 'Media prioridade';
      case Priority.high:
        return 'Alta prioridade';
    }
  }

  String _categoryLabel(TaskCategory category) {
    switch (category) {
      case TaskCategory.work:
        return 'Trabalho';
      case TaskCategory.personal:
        return 'Pessoal';
      case TaskCategory.study:
        return 'Estudos';
      case TaskCategory.health:
        return 'Saude';
      case TaskCategory.other:
        return 'Outros';
    }
  }

  Future<void> _editTask(BuildContext context, Task task) async {
    final titleController = TextEditingController(text: task.title);
    final descriptionController =
        TextEditingController(text: task.description ?? '');

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Editar tarefa'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Titulo'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(labelText: 'Descricao'),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final provider = context.read<TaskProvider>();
                final updated = task.copyWith(
                  title: titleController.text.trim().isEmpty
                      ? task.title
                      : titleController.text.trim(),
                  description: descriptionController.text.trim().isEmpty
                      ? null
                      : descriptionController.text.trim(),
                );
                await provider.updateTask(updated);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
  }
}
