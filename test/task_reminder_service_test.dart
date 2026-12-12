import 'package:daily_flow/features/tasks/data/task_reminder_service.dart';
import 'package:daily_flow/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const task = Task(
    id: 'dentist',
    title: 'موعد طبيب الأسنان',
    category: TaskCategory.personal,
  );

  test('يضمّن اسم المستخدم في نص التذكير', () {
    expect(
      taskReminderBody(task, userName: ' سارة ', showPersonalizedContent: true),
      'يا سارة، حان موعد: موعد طبيب الأسنان',
    );
  });

  test('يخفي التفاصيل افتراضيًا أو عند غياب الاسم', () {
    expect(taskReminderBody(task), 'لديك مهمة حان موعدها.');
    expect(
      taskReminderBody(task, userName: '  ', showPersonalizedContent: true),
      task.title,
    );
  });
}
