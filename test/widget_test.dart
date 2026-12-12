import 'package:daily_flow/app.dart';
import 'package:daily_flow/features/settings/app_settings.dart';
import 'package:daily_flow/features/tasks/data/task_reminder_service.dart';
import 'package:daily_flow/features/tasks/data/task_store.dart';
import 'package:daily_flow/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:daily_flow/features/tasks/presentation/widgets/task_tile.dart';

Finder get _verticalScrollable => find.byWidgetPredicate(
  (widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down,
);
Finder get _taskEditorTextField => find.descendant(
  of: find.byType(AlertDialog).last,
  matching: find.byType(TextField),
);

Future<void> _scrollToBottom(WidgetTester tester) async {
  final scrollable = tester.state<ScrollableState>(_verticalScrollable);
  scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
  await tester.pumpAndSettle();
}

void main() {
  late _MemoryTaskStore taskStore;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'daily_flow.settings.v1': '{"userName":"اختبار"}',
    });
    taskStore = _MemoryTaskStore();
  });

  testWidgets('يمكن إضافة مهمة وتصنيفها وحفظها بعد إعادة فتح التطبيق', (
    tester,
  ) async {
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('لا توجد مهام بعد'),
      300,
      scrollable: _verticalScrollable,
    );
    expect(find.text('لا توجد مهام بعد'), findsOneWidget);
    await tester.tap(find.text('مهمة جديدة'));
    await tester.pumpAndSettle();
    await tester.enterText(_taskEditorTextField, 'مراجعة البريد');
    await tester.tap(find.text('عمل').last);
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();

    await _scrollToBottom(tester);
    expect(find.text('مراجعة البريد'), findsOneWidget);
    expect(taskStore.tasks.single.category, TaskCategory.work);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToBottom(tester);
    expect(find.text('مراجعة البريد'), findsOneWidget);
  });

  testWidgets('يمكن تعديل المهمة وحذفها', (tester) async {
    taskStore.tasks = [
      const Task(
        id: 'existing',
        title: 'مهمة قديمة',
        category: TaskCategory.personal,
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('مهمة قديمة'),
      300,
      scrollable: _verticalScrollable,
    );
    await tester.drag(_verticalScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات المهمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل'));
    await tester.pumpAndSettle();
    await tester.enterText(_taskEditorTextField, 'مهمة معدلة');
    await tester.tap(find.text('صحة').last);
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('مهمة معدلة'), findsOneWidget);
    expect(taskStore.tasks.single.category, TaskCategory.health);

    await tester.scrollUntilVisible(
      find.text('مهمة معدلة'),
      300,
      scrollable: _verticalScrollable,
    );
    await tester.tap(find.byTooltip('خيارات المهمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف').last);
    await tester.pumpAndSettle();

    expect(find.text('مهمة معدلة'), findsNothing);
    expect(taskStore.tasks, isEmpty);
  });

  testWidgets('يرفض حفظ مهمة بعنوان فارغ أو بموعد سابق', (tester) async {
    taskStore.tasks = [
      Task(
        id: 'past',
        title: 'موعد قديم',
        category: TaskCategory.personal,
        dueAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('موعد قديم'),
      300,
      scrollable: _verticalScrollable,
    );
    await tester.tap(find.byTooltip('خيارات المهمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل'));
    await tester.pumpAndSettle();
    await tester.enterText(_taskEditorTextField, '   ');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب اسمًا للمهمة.'), findsOneWidget);

    await tester.enterText(_taskEditorTextField, 'موعد معدل');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('يجب أن يكون الموعد في المستقبل.'), findsOneWidget);
    expect(taskStore.tasks.single.title, 'موعد قديم');
  });

  testWidgets('تصفية المهام حسب التصنيف والتاريخ', (tester) async {
    final today = DateTime.now();
    taskStore.tasks = [
      Task(
        id: 'work-today',
        title: 'عمل اليوم',
        category: TaskCategory.work,
        dueAt: DateTime(today.year, today.month, today.day, 23, 59),
      ),
      const Task(
        id: 'personal-no-date',
        title: 'شخصي بلا موعد',
        category: TaskCategory.personal,
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('عمل').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('عمل اليوم'),
      300,
      scrollable: _verticalScrollable,
    );
    expect(find.text('عمل اليوم'), findsOneWidget);
    expect(find.text('شخصي بلا موعد'), findsNothing);

    await tester.drag(_verticalScrollable, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اليوم'));
    await tester.pumpAndSettle();
    expect(find.text('عمل اليوم'), findsOneWidget);

    await tester.drag(_verticalScrollable, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بلا موعد'));
    await tester.pumpAndSettle();
    expect(find.text('عمل اليوم'), findsNothing);
    expect(find.text('لا توجد مهام تطابق عوامل التصفية'), findsOneWidget);
  });

  testWidgets('إكمال المهمة يلغي تذكيرها', (tester) async {
    final reminderService = _RecordingReminderService();
    final dueAt = DateTime.now().add(const Duration(days: 1));
    taskStore.tasks = [
      Task(
        id: 'reminded',
        title: 'مهمة بتذكير',
        category: TaskCategory.personal,
        dueAt: dueAt,
        reminderEnabled: true,
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(taskStore: taskStore, reminderService: reminderService),
    );
    await tester.pumpAndSettle();
    expect(reminderService.scheduled, contains('reminded'));

    await tester.scrollUntilVisible(
      find.byType(CheckboxListTile),
      300,
      scrollable: _verticalScrollable,
    );
    await tester.drag(_verticalScrollable, const Offset(0, -100));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(reminderService.cancelled, contains('reminded'));
    expect(taskStore.tasks.single.isCompleted, isTrue);
  });

  testWidgets('يوضح رفض إذن التذكير ويحفظ المهمة دونه', (tester) async {
    final reminderService = _RecordingReminderService(permissionGranted: false);
    taskStore.tasks = [
      Task(
        id: 'permission',
        title: 'مهمة مستقبلية',
        category: TaskCategory.personal,
        dueAt: DateTime.now().add(const Duration(days: 2)),
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(taskStore: taskStore, reminderService: reminderService),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('مهمة مستقبلية'),
      300,
      scrollable: _verticalScrollable,
    );
    await tester.drag(_verticalScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات المهمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تذكير عند الموعد'));
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('إذن التذكيرات غير متاح'), findsOneWidget);
    await tester.tap(find.text('متابعة دون تذكير'));
    await tester.pumpAndSettle();

    expect(taskStore.tasks.single.reminderEnabled, isFalse);
    expect(reminderService.scheduled, isEmpty);
  });

  testWidgets('البحث والترتيب حسب الموعد أو الأحدث', (tester) async {
    final now = DateTime.now();
    taskStore.tasks = [
      Task(
        id: 'newer',
        title: 'مهمة أحدث',
        category: TaskCategory.personal,
        dueAt: now.add(const Duration(days: 4)),
      ),
      Task(
        id: 'sooner',
        title: 'موعد أقرب',
        category: TaskCategory.work,
        dueAt: now.add(const Duration(days: 1)),
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToBottom(tester);

    List<String> visibleTaskIds() => tester
        .widgetList<TaskTile>(find.byType(TaskTile))
        .map((tile) => tile.task.id)
        .toList();

    expect(visibleTaskIds(), ['sooner', 'newer']);
    await tester.tap(find.byTooltip('ترتيب المهام'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأحدث أولاً'));
    await tester.pumpAndSettle();
    expect(visibleTaskIds(), ['newer', 'sooner']);

    await tester.enterText(find.byKey(const ValueKey('task-search')), 'أحدث');
    await tester.pumpAndSettle();
    expect(find.text('مهمة أحدث'), findsOneWidget);
    expect(find.text('موعد أقرب'), findsNothing);
  });

  testWidgets('إبراز المتأخرة وتأجيلها إلى الغد', (tester) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    taskStore.tasks = [
      Task(
        id: 'late',
        title: 'مهمة متأخرة',
        category: TaskCategory.work,
        dueAt: DateTime(yesterday.year, yesterday.month, yesterday.day, 9),
      ),
    ];
    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(_verticalScrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('متأخرة').first);
    await tester.pumpAndSettle();
    await _scrollToBottom(tester);
    expect(find.text('متأخرة'), findsWidgets);

    await tester.tap(find.byTooltip('خيارات المهمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأجيل إلى الغد'));
    await tester.pumpAndSettle();

    expect(taskStore.tasks.single.dueAt!.isAfter(DateTime.now()), isTrue);
    expect(
      taskStore.tasks.single.dueAt!.day,
      DateTime.now().add(const Duration(days: 1)).day,
    );
    expect(taskStore.tasks.single.isCompleted, isFalse);
  });

  testWidgets('تغيير الإعدادات يبدل المظهر ويحفظ تفضيلات الأسبوع والتذكير', (
    tester,
  ) async {
    final settingsStore = _MemoryAppSettingsStore();
    final settingsController = AppSettingsController(store: settingsStore);
    addTearDown(settingsController.dispose);
    await settingsController.load();

    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
        settingsController: settingsController,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();

    expect(find.text('إصدار التطبيق'), findsOneWidget);
    expect(find.text('1.0.0'), findsOneWidget);
    expect(find.text('Aura Solutions'), findsOneWidget);
    expect(find.text('mr.mohammad.ksibati@gmail.com'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<ThemeMode>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('فاتح').last);
    await tester.pumpAndSettle();
    expect(settingsController.settings.themeMode, ThemeMode.light);

    await tester.tap(find.byType(DropdownButtonFormField<AppWeekStart>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الاثنين').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تفعيل التذكير افتراضيًا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إظهار الاسم وتفاصيل المهمة في التذكير'));
    await tester.pumpAndSettle();

    expect(settingsStore.settings.weekStart, AppWeekStart.monday);
    expect(settingsStore.settings.defaultReminderEnabled, isTrue);
    expect(settingsStore.settings.showPersonalizedReminder, isTrue);
    expect(settingsController.settings.themeMode, ThemeMode.light);
  });

  testWidgets('يعرض الاسم في الملف الشخصي ويحدّث به التذكيرات', (tester) async {
    final dueAt = DateTime.now().add(const Duration(days: 1));
    taskStore.tasks = [
      Task(
        id: 'named-reminder',
        title: 'موعد طبيب الأسنان',
        category: TaskCategory.personal,
        dueAt: dueAt,
        reminderEnabled: true,
      ),
    ];
    final reminderService = _RecordingReminderService();

    await tester.pumpWidget(
      DailyFlowApp(taskStore: taskStore, reminderService: reminderService),
    );
    await tester.pumpAndSettle();

    expect(reminderService.scheduledNames, ['اختبار']);
    await tester.tap(find.byTooltip('الملف الشخصي'));
    await tester.pumpAndSettle();
    expect(find.text('الملف الشخصي'), findsOneWidget);
    expect(
      find.text('يمكنك تعديل الاسم الذي يظهر في ملفك وتذكيراتك.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'سارة',
    );
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(reminderService.scheduledNames, ['اختبار', 'سارة']);
    expect(reminderService.scheduledDetails, [false, false]);
    expect(find.text('الملف الشخصي'), findsNothing);
  });

  testWidgets('تتكيف الواجهة مع الآيباد وتكبير الخط', (tester) async {
    taskStore.tasks = [
      Task(
        id: 'long-title',
        title: 'مهمة طويلة لاختبار تكيف البطاقة مع حجم الخط الكبير على الشاشات المختلفة',
        category: TaskCategory.work,
        dueAt: DateTime(2026, 12, 12, 14, 30),
      ),
    ];
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      DailyFlowApp(
        taskStore: taskStore,
        reminderService: _FakeReminderService(),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.textContaining('مهمة طويلة'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1024, 1366);
    await tester.pumpAndSettle();
    expect(find.text('يومك يبدأ بخطوة'), findsOneWidget);
    expect(tester.takeException(), isNull);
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

class _MemoryAppSettingsStore implements AppSettingsStore {
  AppSettings settings = const AppSettings(userName: 'اختبار');

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings settings) async {
    this.settings = settings;
  }
}

class _FakeReminderService implements TaskReminderService {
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

class _RecordingReminderService implements TaskReminderService {
  _RecordingReminderService({this.permissionGranted = true});

  final List<String> scheduled = [];
  final List<String?> scheduledNames = [];
  final List<bool> scheduledDetails = [];
  final List<String> cancelled = [];
  final bool permissionGranted;

  @override
  bool get isSupported => true;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> schedule(
    Task task, {
    String? userName,
    bool showPersonalizedContent = false,
  }) async {
    scheduled.add(task.id);
    scheduledNames.add(userName);
    scheduledDetails.add(showPersonalizedContent);
  }

  @override
  Future<void> cancel(String taskId) async {
    cancelled.add(taskId);
  }
}
