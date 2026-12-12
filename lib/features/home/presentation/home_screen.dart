import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../settings/app_settings.dart';
import '../../settings/profile_dialog.dart';
import '../../settings/settings_dialog.dart';
import '../../tasks/application/task_controller.dart';
import '../../tasks/data/task_reminder_service.dart';
import '../../tasks/data/task_store.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/add_task_dialog.dart';
import '../../tasks/presentation/widgets/task_tile.dart';

enum TaskFilter { all, active, completed }

enum TaskDueFilter { all, today, upcoming, overdue, noDate }

enum TaskSortOrder { dueDate, newest }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.taskStore,
    required this.reminderService,
    required this.settingsController,
    super.key,
  });

  final TaskStore taskStore;
  final TaskReminderService reminderService;
  final AppSettingsController settingsController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TaskController _taskController;
  TaskFilter _filter = TaskFilter.all;
  TaskCategory? _categoryFilter;
  TaskDueFilter _dueFilter = TaskDueFilter.all;
  TaskSortOrder _sortOrder = TaskSortOrder.dueDate;
  String _searchQuery = '';

  List<Task> get _tasks => _taskController.tasks;
  bool get _isLoading => _taskController.isLoading;
  bool get _isSaving => _taskController.isSaving;
  Object? get _loadError => _taskController.loadError;

  @override
  void initState() {
    super.initState();
    _taskController = TaskController(taskStore: widget.taskStore)
      ..addListener(_onTasksChanged);
    _loadTasks();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _profileName.isEmpty) {
        _showProfile(isFirstRun: true);
      }
    });
  }

  @override
  void dispose() {
    _taskController
      ..removeListener(_onTasksChanged)
      ..dispose();
    super.dispose();
  }

  void _onTasksChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadTasks() async {
    await _taskController.load();
    if (!mounted || _loadError != null) return;
    final tasks = _tasks;

    if (!widget.reminderService.isSupported) return;
    try {
      await widget.reminderService.initialize();
    } catch (_) {
      if (mounted) {
        _showMessage('تعذر تجهيز التذكيرات. تحقق من إعدادات الجهاز.');
      }
      return;
    }

    for (final task in tasks) {
      if (!task.reminderEnabled || task.isCompleted) continue;
      try {
        await widget.reminderService.schedule(
          task,
          userName: _profileName,
          showPersonalizedContent:
              widget.settingsController.settings.showPersonalizedReminder,
        );
      } catch (_) {
        if (mounted) {
          _showMessage('تعذر استعادة تذكير «${task.title}».');
        }
      }
    }
  }

  List<Task> get _todayTasks {
    final today = DateTime.now();
    return _tasks.where((task) {
      final dueAt = task.dueAt;
      return dueAt == null ||
          (dueAt.year == today.year &&
              dueAt.month == today.month &&
              dueAt.day == today.day);
    }).toList();
  }

  int get _todayCompletedCount =>
      _todayTasks.where((task) => task.isCompleted).length;

  List<Task> get _visibleTasks {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final query = _searchQuery.trim().toLowerCase();
    final matchingTasks = _tasks.where((task) {
      final matchesCompletion = switch (_filter) {
        TaskFilter.all => true,
        TaskFilter.active => !task.isCompleted,
        TaskFilter.completed => task.isCompleted,
      };
      final matchesCategory =
          _categoryFilter == null || task.category == _categoryFilter;
      final matchesSearch =
          query.isEmpty || task.title.toLowerCase().contains(query);
      final dueAt = task.dueAt;
      final matchesDueDate = switch (_dueFilter) {
        TaskDueFilter.all => true,
        TaskDueFilter.today =>
          dueAt != null &&
              dueAt.year == today.year &&
              dueAt.month == today.month &&
              dueAt.day == today.day,
        TaskDueFilter.upcoming => dueAt != null && !dueAt.isBefore(tomorrow),
        TaskDueFilter.overdue =>
          dueAt != null && dueAt.isBefore(now) && !task.isCompleted,
        TaskDueFilter.noDate => dueAt == null,
      };
      return matchesCompletion &&
          matchesCategory &&
          matchesSearch &&
          matchesDueDate;
    }).toList();
    if (_sortOrder == TaskSortOrder.dueDate) {
      matchingTasks.sort((first, second) {
        final firstDueAt = first.dueAt;
        final secondDueAt = second.dueAt;
        if (firstDueAt == null) return secondDueAt == null ? 0 : 1;
        if (secondDueAt == null) return -1;
        return firstDueAt.compareTo(secondDueAt);
      });
    }
    return matchingTasks;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading || _isSaving || _loadError != null
            ? null
            : () => _showTaskEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('مهمة جديدة'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? _buildLoadError(context)
          : SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // يتحول ملخص اليوم إلى عمودين عند توفر مساحة الأجهزة اللوحية.
                  final isWide = constraints.maxWidth >= 760;
                  final horizontalPadding = isWide ? 32.0 : 20.0;

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          18,
                          horizontalPadding,
                          100,
                        ),
                        children: [
                          _buildTopBar(context),
                          const SizedBox(height: 32),
                          _buildGreeting(context),
                          const SizedBox(height: 20),
                          _buildOverview(context, isWide: isWide),
                          const SizedBox(height: 30),
                          _buildTaskHeader(context),
                          const SizedBox(height: 16),
                          _buildSearchAndSort(context),
                          const SizedBox(height: 12),
                          _buildFilters(context),
                          const SizedBox(height: 16),
                          if (_visibleTasks.isEmpty)
                            _buildEmptyState(context)
                          else
                            ..._visibleTasks.map(
                              (task) => IgnorePointer(
                                ignoring: _isSaving,
                                child: TaskTile(
                                  key: ValueKey(task.id),
                                  task: task,
                                  onChanged: (isCompleted) =>
                                      _toggleTask(task, isCompleted),
                                  onEdit: () => _showTaskEditor(task: task),
                                  onDelete: () => _deleteTask(task),
                                  onSnooze: () => _snoozeTask(task),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _buildLoadError(BuildContext context) {
    final colors = context.appPalette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, color: colors.danger, size: 44),
            const SizedBox(height: 12),
            Text(
              'تعذر تحميل مهامك',
              style: TextStyle(
                color: colors.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'تحقق من مساحة التخزين على الجهاز ثم أعد المحاولة.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                _loadTasks();
              },
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final colors = context.appPalette;
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Icon(Icons.auto_awesome_rounded, color: colors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'مهماتي',
            style: TextStyle(
              color: colors.text,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: 'الإشعارات',
          onPressed: () {
            final count = _tasks
                .where((task) => task.reminderEnabled && !task.isCompleted)
                .length;
            _showMessage(
              count == 0
                  ? 'لا توجد تذكيرات مفعّلة حاليًا'
                  : 'لديك $count تذكيرات مفعّلة',
            );
          },
          icon: const Icon(Icons.notifications_none_rounded),
          color: colors.muted,
        ),
        IconButton(
          tooltip: 'الإعدادات',
          onPressed: _showSettings,
          icon: const Icon(Icons.settings_outlined),
          color: colors.muted,
        ),
        IconButton(
          tooltip: 'الملف الشخصي',
          onPressed: _showProfile,
          icon: CircleAvatar(
            radius: 21,
            backgroundColor: colors.surfaceRaised,
            child: Icon(Icons.person_outline_rounded, color: colors.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildGreeting(BuildContext context) {
    final colors = context.appPalette;
    final date = DateTime.now();
    final weekdays = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    final months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${weekdays[date.weekday - 1]}، ${date.day} ${months[date.month - 1]}',
          style: TextStyle(
            color: colors.primary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'يومك يبدأ بخطوة',
          style: TextStyle(
            color: colors.text,
            fontSize: 29,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'رتّب أولوياتك وأنجز ما يهمك.',
          style: TextStyle(color: colors.muted, fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildOverview(BuildContext context, {required bool isWide}) {
    final colors = context.appPalette;
    final progress = _todayTasks.isEmpty
        ? 0.0
        : _todayCompletedCount / _todayTasks.length;
    final summaryCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'إنجاز اليوم',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$_todayCompletedCount / ${_todayTasks.length}',
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: colors.border,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _tasks.isEmpty
                ? 'أضف أول مهمة وابدأ يومك'
                : _todayTasks.isEmpty
                ? 'لا توجد مهام مستحقة اليوم'
                : 'أنجزت ${(progress * 100).round()}٪ من مهامك',
            style: TextStyle(color: colors.muted, fontSize: 13),
          ),
        ],
      ),
    );

    final focusCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [colors.surfaceRaised, colors.surface],
        ),
        border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.bolt_rounded, color: colors.warning, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'خطوة صغيرة كل يوم',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'الاستمرارية تصنع الفرق.',
                  style: TextStyle(color: colors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isWide) {
      return Row(
        children: [
          Expanded(child: summaryCard),
          const SizedBox(width: 16),
          Expanded(child: focusCard),
        ],
      );
    }

    return Column(
      children: [summaryCard, const SizedBox(height: 12), focusCard],
    );
  }

  Widget _buildTaskHeader(BuildContext context) {
    final colors = context.appPalette;
    return Row(
      children: [
        Expanded(
          child: Text(
            'كل المهام',
            style: TextStyle(
              color: colors.text,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          '${_visibleTasks.length} من ${_tasks.length}',
          style: TextStyle(color: colors.muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildSearchAndSort(BuildContext context) {
    final colors = context.appPalette;
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('task-search'),
            textDirection: TextDirection.rtl,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              hintText: 'ابحث عن مهمة',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () => setState(() => _searchQuery = ''),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        PopupMenuButton<TaskSortOrder>(
          tooltip: 'ترتيب المهام',
          initialValue: _sortOrder,
          onSelected: (order) => setState(() => _sortOrder = order),
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: TaskSortOrder.dueDate,
              child: Text('حسب الموعد'),
            ),
            PopupMenuItem(
              value: TaskSortOrder.newest,
              child: Text('الأحدث أولاً'),
            ),
          ],
          icon: Icon(Icons.sort_rounded, color: colors.muted),
        ),
      ],
    );
  }

  Widget _buildFilters(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _filterRow([
          _filterChip(context, TaskFilter.all, 'الكل'),
          _filterChip(context, TaskFilter.active, 'قيد التنفيذ'),
          _filterChip(context, TaskFilter.completed, 'مكتملة'),
        ]),
        const SizedBox(height: 8),
        _filterRow([
          _categoryChip(context, null, 'كل التصنيفات'),
          _categoryChip(context, TaskCategory.personal, 'شخصي'),
          _categoryChip(context, TaskCategory.work, 'عمل'),
          _categoryChip(context, TaskCategory.health, 'صحة'),
        ]),
        const SizedBox(height: 8),
        _filterRow([
          _dueChip(context, TaskDueFilter.all, 'كل المواعيد'),
          _dueChip(context, TaskDueFilter.today, 'اليوم'),
          _dueChip(context, TaskDueFilter.upcoming, 'قادمة'),
          _dueChip(context, TaskDueFilter.overdue, 'متأخرة'),
          _dueChip(context, TaskDueFilter.noDate, 'بلا موعد'),
        ]),
      ],
    );
  }

  Widget _filterRow(List<Widget> chips) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < chips.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            chips[index],
          ],
        ],
      ),
    );
  }

  Widget _filterChip(BuildContext context, TaskFilter filter, String label) {
    final colors = context.appPalette;
    final selected = _filter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = filter),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? colors.background : colors.muted,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      side: BorderSide(color: selected ? colors.primary : colors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    );
  }

  Widget _categoryChip(
    BuildContext context,
    TaskCategory? category,
    String label,
  ) {
    final selected = _categoryFilter == category;
    return _buildChoiceChip(
      context: context,
      selected: selected,
      label: label,
      onSelected: () => setState(() => _categoryFilter = category),
    );
  }

  Widget _dueChip(BuildContext context, TaskDueFilter filter, String label) {
    return _buildChoiceChip(
      context: context,
      selected: _dueFilter == filter,
      label: label,
      onSelected: () => setState(() => _dueFilter = filter),
    );
  }

  Widget _buildChoiceChip({
    required BuildContext context,
    required bool selected,
    required String label,
    required VoidCallback onSelected,
  }) {
    final colors = context.appPalette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? colors.background : colors.muted,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: colors.primary,
      backgroundColor: colors.surface,
      side: BorderSide(color: selected ? colors.primary : colors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colors = context.appPalette;
    final hasFilters =
        _filter != TaskFilter.all ||
        _categoryFilter != null ||
        _dueFilter != TaskDueFilter.all ||
        _searchQuery.isNotEmpty;
    final message = hasFilters
        ? 'لا توجد مهام تطابق عوامل التصفية'
        : switch (_filter) {
            TaskFilter.all => 'لا توجد مهام بعد',
            TaskFilter.active => 'أنجزت كل مهامك',
            TaskFilter.completed => 'لا توجد مهام مكتملة بعد',
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 42,
            color: colors.muted,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!hasFilters && _filter == TaskFilter.all) ...[
            const SizedBox(height: 6),
            Text(
              'اضغط على «مهمة جديدة» لإضافة أول مهمة.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showTaskEditor({Task? task}) async {
    final draft = await showDialog<TaskDraft>(
      context: context,
      builder: (_) => TaskEditorDialog(
        task: task,
        weekStart: widget.settingsController.settings.weekStart,
        defaultReminderEnabled:
            widget.settingsController.settings.defaultReminderEnabled,
      ),
    );

    if (draft == null || !mounted) return;

    var reminderEnabled = draft.reminderEnabled;
    if (reminderEnabled) {
      if (!widget.reminderService.isSupported) {
        reminderEnabled = false;
        _showMessage('التذكيرات غير مدعومة على هذا الجهاز.');
      } else {
        try {
          final permitted = await widget.reminderService.requestPermission();
          if (!mounted) return;
          if (!permitted) {
            reminderEnabled = false;
            await _showReminderPermissionExplanation();
            if (!mounted) return;
          }
        } catch (_) {
          if (!mounted) return;
          reminderEnabled = false;
          _showMessage(
            'تعذر طلب إذن التذكيرات. يمكنك تفعيلها من إعدادات الجهاز.',
          );
        }
      }
    }

    if (!mounted) return;

    final updatedTask = Task(
      id: task?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: draft.title,
      category: draft.category,
      isCompleted: task?.isCompleted ?? false,
      dueAt: draft.dueAt,
      reminderEnabled: reminderEnabled,
      recurrence: draft.recurrence,
      recurrenceGroupId: draft.recurrence == TaskRecurrence.none
          ? null
          : task?.recurrenceGroupId ?? task?.id,
    );
    try {
      await _taskController.save(updatedTask);
    } catch (_) {
      if (mounted) _showMessage('تعذر حفظ المهمة. حاول مرة أخرى.');
      return;
    }
    _filter = TaskFilter.all;
    _categoryFilter = null;
    _dueFilter = TaskDueFilter.all;

    if (task != null && task.reminderEnabled) {
      await _runReminderAction(() => widget.reminderService.cancel(task.id));
    }
    if (updatedTask.reminderEnabled) {
      await _scheduleReminder(updatedTask);
    }
  }

  Future<void> _toggleTask(Task task, bool isCompleted) async {
    late final TaskCompletionResult result;
    try {
      result = await _taskController.setCompleted(task.id, isCompleted);
    } catch (_) {
      if (mounted) _showMessage('تعذر تحديث حالة المهمة. حاول مرة أخرى.');
      return;
    }

    if (isCompleted) {
      await _runReminderAction(() => widget.reminderService.cancel(task.id));
      final nextOccurrence = result.nextOccurrence;
      if (nextOccurrence?.reminderEnabled ?? false) {
        await _scheduleReminder(nextOccurrence!);
      }
    } else if (task.reminderEnabled) {
      await _scheduleReminder(task.copyWith(isCompleted: false));
    }
    for (final occurrenceId in result.removedOccurrenceIds) {
      await _runReminderAction(
        () => widget.reminderService.cancel(occurrenceId),
      );
    }
  }

  Future<void> _snoozeTask(Task task) async {
    final dueAt = task.dueAt;
    if (dueAt == null) return;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final nextDueAt = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
      dueAt.hour,
      dueAt.minute,
    );
    final updatedTask = task.copyWith(dueAt: nextDueAt);
    try {
      await _taskController.save(updatedTask);
    } catch (_) {
      if (mounted) _showMessage('تعذر تأجيل المهمة. حاول مرة أخرى.');
      return;
    }
    if (updatedTask.reminderEnabled) await _scheduleReminder(updatedTask);
    if (mounted) _showMessage('تم تأجيل المهمة إلى الغد.');
  }

  Future<void> _deleteTask(Task task) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المهمة؟'),
        content: Text('سيتم حذف «${task.title}» نهائيًا من هذا الجهاز.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    try {
      await _taskController.delete(task.id);
    } catch (_) {
      if (mounted) _showMessage('تعذر حذف المهمة. حاول مرة أخرى.');
      return;
    }
    if (task.reminderEnabled) {
      await _runReminderAction(() => widget.reminderService.cancel(task.id));
    }
  }

  Future<void> _scheduleReminder(Task task) async {
    try {
      await widget.reminderService.schedule(
        task,
        userName: _profileName,
        showPersonalizedContent:
            widget.settingsController.settings.showPersonalizedReminder,
      );
    } catch (_) {
      if (!mounted) return;
      final withoutReminder = task.copyWith(reminderEnabled: false);
      try {
        await _taskController.save(withoutReminder);
      } catch (_) {
        if (mounted) {
          _showMessage('تعذر جدولة التذكير أو تحديث المهمة. حاول مرة أخرى.');
        }
        return;
      }
      if (mounted) _showMessage('حُفظت المهمة لكن تعذرت جدولة التذكير.');
    }
  }

  String get _profileName =>
      widget.settingsController.settings.userName?.trim() ?? '';

  Future<void> _showProfile({bool isFirstRun = false}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: !isFirstRun,
      builder: (_) => ProfileDialog(
        initialName: _profileName,
        isFirstRun: isFirstRun,
        onSave: _saveProfile,
      ),
    );
  }

  Future<void> _saveProfile(String name) async {
    final settings = widget.settingsController.settings;
    await widget.settingsController.update(settings.copyWith(userName: name));
    await _refreshReminders();
  }

  Future<void> _refreshReminders() async {
    if (!widget.reminderService.isSupported) return;
    var failedToReschedule = false;
    for (final task in _tasks) {
      if (!task.reminderEnabled || task.isCompleted) continue;
      try {
        await widget.reminderService.schedule(
          task,
          userName: _profileName,
          showPersonalizedContent:
              widget.settingsController.settings.showPersonalizedReminder,
        );
      } catch (_) {
        failedToReschedule = true;
      }
    }
    if (failedToReschedule && mounted) {
      _showMessage('تعذر تحديث بعض التذكيرات. تحقق من إعدادات الجهاز.');
    }
  }

  Future<void> _runReminderAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) _showMessage('تعذر تحديث التذكير. تحقق من إعدادات الجهاز.');
    }
  }

  Future<void> _showReminderPermissionExplanation() {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إذن التذكيرات غير متاح'),
        content: const Text(
          'لم تسمح بإشعارات التطبيق أو بالتنبيهات الدقيقة. ستُحفظ المهمة دون '
          'تذكير. يمكنك السماح بها لاحقًا من إعدادات الإشعارات في جهازك.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('متابعة دون تذكير'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSettings() async {
    await showDialog<void>(
      context: context,
      builder: (_) => SettingsDialog(
        controller: widget.settingsController,
        onPersonalizedReminderChanged: _refreshReminders,
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
