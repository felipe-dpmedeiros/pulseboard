import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../database/task_dao.dart';
import '../models/subtask.dart';
import '../models/task.dart';
import '../utils/productivity_calculator.dart';

class TaskProvider extends ChangeNotifier {
  TaskProvider({TaskDao? taskDao}) : _taskDao = taskDao ?? const TaskDao();

  final TaskDao _taskDao;
  final Uuid _uuid = const Uuid();

  List<Task> _tasks = <Task>[];
  TaskFilter _currentFilter = TaskFilter.all;
  List<Task> _sortedTasks = <Task>[];
  List<Task> _todayTasks = <Task>[];
  List<Task> _pendingTasks = <Task>[];
  List<Task> _completedTasks = <Task>[];
  List<Task> _highPriorityTasks = <Task>[];
  int _completedCount = 0;
  int _pendingCount = 0;
  int _completedTodayCount = 0;
  double _productivityPercent = 0;
  List<Task> _upcomingTasks = <Task>[];

  List<Task> get tasks => List.unmodifiable(_tasks);
  TaskFilter get currentFilter => _currentFilter;

  List<Task> get filteredTasks {
    switch (_currentFilter) {
      case TaskFilter.all:
        return _sortedTasks;
      case TaskFilter.today:
        return _todayTasks;
      case TaskFilter.pending:
        return _pendingTasks;
      case TaskFilter.completed:
        return _completedTasks;
      case TaskFilter.highPriority:
        return _highPriorityTasks;
    }
  }

  int get totalCount => _tasks.length;
  int get completedCount => _completedCount;
  int get pendingCount => _pendingCount;
  int get completedTodayCount => _completedTodayCount;
  double get productivityPercent => _productivityPercent;
  List<Task> get upcomingTasks => List<Task>.unmodifiable(_upcomingTasks);

  Future<void> loadTasks() async {
    _tasks = await _taskDao.getAll();
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  void setFilter(TaskFilter filter) {
    _currentFilter = filter;
    notifyListeners();
  }

  Future<void> addTask(Task task) async {
    await _taskDao.insert(task);
    _tasks = [task, ..._tasks];
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Future<void> createTask({
    required String title,
    String? description,
    DateTime? dueDate,
    required Priority priority,
    required TaskCategory category,
  }) async {
    final task = Task(
      id: _uuid.v4(),
      title: title,
      description: description,
      dueDate: dueDate,
      priority: priority,
      category: category,
      isCompleted: false,
      subtasks: const <Subtask>[],
      createdAt: DateTime.now(),
    );
    await addTask(task);
  }

  Future<void> toggleTask(String id) async {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index == -1) {
      return;
    }

    final updated =
        _tasks[index].copyWith(isCompleted: !_tasks[index].isCompleted);
    await _taskDao.update(updated);
    _tasks[index] = updated;
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Future<void> deleteTask(String id) async {
    await _taskDao.delete(id);
    _tasks.removeWhere((task) => task.id == id);
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Future<void> updateTask(Task task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index == -1) {
      return;
    }

    await _taskDao.update(task);
    _tasks[index] = task;
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  Future<void> addSubtask(String taskId, String title) async {
    final task = findById(taskId);
    if (task == null) {
      return;
    }

    final updated = task.copyWith(
      subtasks: [
        ...task.subtasks,
        Subtask(id: _uuid.v4(), title: title, isDone: false),
      ],
    );
    await updateTask(updated);
  }

  Future<void> toggleSubtask(String taskId, String subtaskId) async {
    final task = findById(taskId);
    if (task == null) {
      return;
    }

    final updatedSubtasks = task.subtasks
        .map(
          (subtask) => subtask.id == subtaskId
              ? subtask.copyWith(isDone: !subtask.isDone)
              : subtask,
        )
        .toList();

    await updateTask(task.copyWith(subtasks: updatedSubtasks));
  }

  Future<void> clearAll() async {
    await _taskDao.clearAll();
    _tasks = <Task>[];
    _recomputeDerivedMetrics();
    notifyListeners();
  }

  void _recomputeDerivedMetrics() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _sortedTasks = List<Task>.unmodifiable(
      [..._tasks]..sort((a, b) {
          final aDate = a.dueDate ?? DateTime(9999);
          final bDate = b.dueDate ?? DateTime(9999);
          return aDate.compareTo(bDate);
        }),
    );

    final todayTasks = <Task>[];
    final pendingTasks = <Task>[];
    final completedTasks = <Task>[];
    final highPriorityTasks = <Task>[];
    final upcoming = <Task>[];

    var completedCount = 0;
    var completedTodayCount = 0;

    for (final task in _sortedTasks) {
      final due = task.dueDate;
      final dueDateOnly =
          due == null ? null : DateTime(due.year, due.month, due.day);
      final isDueToday = dueDateOnly != null &&
          dueDateOnly.year == today.year &&
          dueDateOnly.month == today.month &&
          dueDateOnly.day == today.day;

      if (isDueToday) {
        todayTasks.add(task);
      }

      if (task.isCompleted) {
        completedCount++;
        completedTasks.add(task);
        if (isDueToday) {
          completedTodayCount++;
        }
      } else {
        pendingTasks.add(task);
      }

      if (task.priority == Priority.high) {
        highPriorityTasks.add(task);
      }

      if (upcoming.length < 3 &&
          dueDateOnly != null &&
          (dueDateOnly.isAtSameMomentAs(today) || dueDateOnly.isAfter(today))) {
        upcoming.add(task);
      }
    }

    _completedCount = completedCount;
    _pendingCount = _tasks.length - completedCount;
    _completedTodayCount = completedTodayCount;

    _productivityPercent = ProductivityCalculator.fromCounts(
      completed: _completedCount,
      total: _tasks.length,
    );

    _todayTasks = List<Task>.unmodifiable(todayTasks);
    _pendingTasks = List<Task>.unmodifiable(pendingTasks);
    _completedTasks = List<Task>.unmodifiable(completedTasks);
    _highPriorityTasks = List<Task>.unmodifiable(highPriorityTasks);
    _upcomingTasks = List<Task>.unmodifiable(upcoming);
  }

  Task? findById(String id) {
    for (final task in _tasks) {
      if (task.id == id) {
        return task;
      }
    }
    return null;
  }
}
