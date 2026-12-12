import 'package:flutter/foundation.dart';

import '../data/task_store.dart';
import '../domain/task.dart';

class TaskCompletionResult {
  const TaskCompletionResult({
    this.nextOccurrence,
    this.removedOccurrenceIds = const [],
  });

  final Task? nextOccurrence;
  final List<String> removedOccurrenceIds;
}

class TaskController extends ChangeNotifier {
  TaskController({required this._taskStore});

  final TaskStore _taskStore;
  List<Task> _tasks = [];
  bool _isLoading = true;
  bool _isSaving = false;
  Object? _loadError;

  List<Task> get tasks => List.unmodifiable(_tasks);
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  Object? get loadError => _loadError;

  Future<void> load() async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      _tasks = await _taskStore.loadTasks();
    } catch (error) {
      _loadError = error;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> save(Task task) async {
    final nextTasks = [..._tasks];
    final index = nextTasks.indexWhere((item) => item.id == task.id);
    if (index == -1) {
      nextTasks.insert(0, task);
    } else {
      nextTasks[index] = task;
    }
    await _persist(nextTasks);
  }

  Future<TaskCompletionResult> setCompleted(
    String taskId,
    bool isCompleted,
  ) async {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return const TaskCompletionResult();

    final nextTasks = [..._tasks];
    final task = nextTasks[index];
    if (task.isCompleted == isCompleted) return const TaskCompletionResult();

    final groupId = task.recurrenceGroupId ?? task.id;
    final removedOccurrenceIds = <String>[];
    Task? nextOccurrence;
    if (isCompleted &&
        task.recurrence != TaskRecurrence.none &&
        task.dueAt != null) {
      final completedTask = task.copyWith(
        isCompleted: true,
        recurrenceGroupId: groupId,
      );
      nextTasks[index] = completedTask;
      nextOccurrence = _nextOccurrence(completedTask, groupId);
      nextTasks.insert(0, nextOccurrence);
    } else if (isCompleted) {
      nextTasks[index] = task.copyWith(isCompleted: true);
    } else {
      nextTasks[index] = task.copyWith(
        isCompleted: false,
        recurrenceGroupId: task.recurrence == TaskRecurrence.none
            ? task.recurrenceGroupId
            : groupId,
      );
      if (task.recurrence != TaskRecurrence.none) {
        nextTasks.removeWhere((occurrence) {
          final shouldRemove =
              occurrence.id != task.id &&
              (occurrence.recurrenceGroupId ?? occurrence.id) == groupId &&
              !occurrence.isCompleted;
          if (shouldRemove) removedOccurrenceIds.add(occurrence.id);
          return shouldRemove;
        });
      }
    }

    await _persist(nextTasks);
    return TaskCompletionResult(
      nextOccurrence: nextOccurrence,
      removedOccurrenceIds: removedOccurrenceIds,
    );
  }

  Future<void> delete(String taskId) async {
    final nextTasks = _tasks.where((task) => task.id != taskId).toList();
    if (nextTasks.length == _tasks.length) return;
    await _persist(nextTasks);
  }

  Task _nextOccurrence(Task completedTask, String groupId) {
    final dueAt = completedTask.dueAt!;
    final dayOffset = completedTask.recurrence == TaskRecurrence.daily ? 1 : 7;
    final nextDueAt = DateTime(
      dueAt.year,
      dueAt.month,
      dueAt.day + dayOffset,
      dueAt.hour,
      dueAt.minute,
    );
    return Task(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: completedTask.title,
      category: completedTask.category,
      dueAt: nextDueAt,
      reminderEnabled: completedTask.reminderEnabled,
      recurrence: completedTask.recurrence,
      recurrenceGroupId: groupId,
    );
  }

  Future<void> _persist(List<Task> nextTasks) async {
    if (_isSaving) throw StateError('يوجد تحديث آخر قيد الحفظ.');
    _isSaving = true;
    notifyListeners();
    try {
      await _taskStore.saveTasks(nextTasks);
      _tasks = nextTasks;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
