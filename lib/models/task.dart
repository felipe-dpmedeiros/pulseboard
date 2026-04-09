import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'subtask.dart';

enum Priority { low, medium, high }

enum TaskCategory { work, personal, study, health, other }

enum TaskFilter { all, today, pending, completed, highPriority }

class Task extends Equatable {
  const Task({
    required this.id,
    required this.title,
    this.description,
    this.dueDate,
    required this.priority,
    required this.category,
    required this.isCompleted,
    required this.subtasks,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String? description;
  final DateTime? dueDate;
  final Priority priority;
  final TaskCategory category;
  final bool isCompleted;
  final List<Subtask> subtasks;
  final DateTime createdAt;

  Task copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? dueDate,
    Priority? priority,
    TaskCategory? category,
    bool? isCompleted,
    List<Subtask>? subtasks,
    DateTime? createdAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      subtasks: subtasks ?? this.subtasks,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'dueDate': dueDate?.millisecondsSinceEpoch,
      'priority': priority.name,
      'category': category.name,
      'isCompleted': isCompleted ? 1 : 0,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'subtasks': jsonEncode(
        subtasks.map((subtask) => subtask.toMap()).toList(),
      ),
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    final rawSubtasks = map['subtasks'] as String?;
    final decodedSubtasks = rawSubtasks == null || rawSubtasks.isEmpty
        ? <Subtask>[]
        : (jsonDecode(rawSubtasks) as List<dynamic>)
            .map((item) => Subtask.fromMap(item as Map<String, dynamic>))
            .toList();

    return Task(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      dueDate: map['dueDate'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map['dueDate'] as int),
      priority: Priority.values.firstWhere(
        (value) => value.name == map['priority'],
        orElse: () => Priority.medium,
      ),
      category: TaskCategory.values.firstWhere(
        (value) => value.name == map['category'],
        orElse: () => TaskCategory.other,
      ),
      isCompleted: (map['isCompleted'] as int? ?? 0) == 1,
      subtasks: decodedSubtasks,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        dueDate,
        priority,
        category,
        isCompleted,
        subtasks,
        createdAt,
      ];
}
