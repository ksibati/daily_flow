import 'package:daily_flow/features/tasks/application/task_controller.dart';
import 'package:daily_flow/features/tasks/data/task_store.dart';
import 'package:daily_flow/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('إكمال مهمة يومية ينشئ الموعد التالي وإلغاء الإكمال يزيله', () async {
    final store = _MemoryTaskStore();
    final controller = TaskController(taskStore: store);
    await controller.load();
    final dueAt = DateTime(2026, 12, 10, 9, 15);
    final task = Task(
      id: 'daily-root',
      title: 'دواء الصباح',
      category: TaskCategory.health,
      dueAt: dueAt,
      reminderEnabled: true,
      recurrence: TaskRecurrence.daily,
    );
    await controller.save(task);

    final completion = await controller.setCompleted(task.id, true);

    expect(controller.tasks, hasLength(2));
    expect(
      controller.tasks.singleWhere((item) => item.id == task.id).isCompleted,
      isTrue,
    );
    expect(completion.nextOccurrence?.dueAt, DateTime(2026, 12, 11, 9, 15));
    expect(completion.nextOccurrence?.recurrenceGroupId, task.id);

    final undo = await controller.setCompleted(task.id, false);
    expect(controller.tasks, hasLength(1));
    expect(controller.tasks.single.isCompleted, isFalse);
    expect(undo.removedOccurrenceIds, [completion.nextOccurrence!.id]);
  });

  test('المهمة الأسبوعية تحافظ على وقت الموعد واليوم بعد سبعة أيام', () async {
    final store = _MemoryTaskStore();
    final controller = TaskController(taskStore: store);
    await controller.load();
    final task = Task(
      id: 'weekly',
      title: 'مراجعة أسبوعية',
      category: TaskCategory.work,
      dueAt: DateTime(2026, 12, 7, 16, 45),
      recurrence: TaskRecurrence.weekly,
    );
    await controller.save(task);

    final result = await controller.setCompleted(task.id, true);

    expect(result.nextOccurrence?.dueAt, DateTime(2026, 12, 14, 16, 45));
    expect(result.nextOccurrence?.recurrence, TaskRecurrence.weekly);
  });
}

class _MemoryTaskStore implements TaskStore {
  List<Task> tasks = [];

  @override
  Future<List<Task>> loadTasks() async => List.of(tasks);

  @override
  Future<void> saveTasks(List<Task> tasks) async {
    this.tasks = List.of(tasks);
  }
}
