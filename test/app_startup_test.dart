import 'dart:async';

import 'package:daily_flow/app.dart';
import 'package:daily_flow/features/settings/app_settings.dart';
import 'package:daily_flow/features/tasks/data/task_reminder_service.dart';
import 'package:daily_flow/features/tasks/data/task_store.dart';
import 'package:daily_flow/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('يعرض حالة تحميل الإعدادات حتى اكتمال القراءة', (tester) async {
    final completer = Completer<AppSettings>();
    final controller = AppSettingsController(
      store: _ControlledSettingsStore(() => completer.future),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: _EmptyTaskStore(),
        reminderService: _UnsupportedReminderService(),
        settingsController: controller,
      ),
    );

    expect(find.text('جارٍ تحميل الإعدادات...'), findsOneWidget);

    completer.complete(
      const AppSettings(themeMode: ThemeMode.light, userName: 'سارة'),
    );
    await tester.pumpAndSettle();

    expect(find.text('يومك يبدأ بخطوة'), findsOneWidget);
    expect(controller.settings.themeMode, ThemeMode.light);
  });

  testWidgets('يعرض فشل التحميل ويتيح المتابعة بالإعدادات الافتراضية', (
    tester,
  ) async {
    final controller = AppSettingsController(
      store: _ControlledSettingsStore(
        () => Future<AppSettings>.error(StateError('settings unavailable')),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: _EmptyTaskStore(),
        reminderService: _UnsupportedReminderService(),
        settingsController: controller,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تعذر تحميل الإعدادات المحفوظة.'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);

    await tester.tap(find.text('المتابعة بالإعدادات الافتراضية'));
    await tester.pumpAndSettle();

    expect(find.text('ما الاسم الذي تفضّل أن نناديك به؟'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'سارة',
    );
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();

    expect(find.text('يومك يبدأ بخطوة'), findsOneWidget);
    expect(controller.loadError, isNull);
    expect(controller.settings.userName, 'سارة');
  });

  testWidgets('يطلب الاسم أول مرة ويحفظه للملف الشخصي', (tester) async {
    final controller = AppSettingsController(
      store: _ControlledSettingsStore(() async => const AppSettings()),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: _EmptyTaskStore(),
        reminderService: _UnsupportedReminderService(),
        settingsController: controller,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ما الاسم الذي تفضّل أن نناديك به؟'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'ليلى',
    );
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();

    expect(controller.settings.userName, 'ليلى');
    expect(find.text('يومك يبدأ بخطوة'), findsOneWidget);
  });

  testWidgets('يمكن إعادة محاولة تحميل الإعدادات بعد فشل مؤقت', (tester) async {
    var shouldFail = true;
    final controller = AppSettingsController(
      store: _ControlledSettingsStore(() async {
        if (shouldFail) throw StateError('temporary failure');
        return const AppSettings(themeMode: ThemeMode.light, userName: 'سارة');
      }),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: _EmptyTaskStore(),
        reminderService: _UnsupportedReminderService(),
        settingsController: controller,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('تعذر تحميل الإعدادات المحفوظة.'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(find.text('يومك يبدأ بخطوة'), findsOneWidget);
    expect(controller.settings.themeMode, ThemeMode.light);
  });
}

class _ControlledSettingsStore implements AppSettingsStore {
  _ControlledSettingsStore(this.onLoad);

  final Future<AppSettings> Function() onLoad;

  @override
  Future<AppSettings> load() => onLoad();

  @override
  Future<void> save(AppSettings settings) async {}
}

class _EmptyTaskStore implements TaskStore {
  @override
  Future<List<Task>> loadTasks() async => [];

  @override
  Future<void> saveTasks(List<Task> tasks) async {}
}

class _UnsupportedReminderService implements TaskReminderService {
  @override
  bool get isSupported => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule(
    Task task, {
    String? userName,
    bool showPersonalizedContent = false,
  }) async {}

  @override
  Future<void> cancel(String taskId) async {}
}
