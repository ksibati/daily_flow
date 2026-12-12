import 'package:material_ui/material_ui.dart';

import '../../settings/app_settings.dart';
import '../domain/task.dart';

class TaskEditorDialog extends StatefulWidget {
  const TaskEditorDialog({
    this.task,
    this.weekStart = AppWeekStart.sunday,
    this.defaultReminderEnabled = false,
    super.key,
  });

  final Task? task;
  final AppWeekStart weekStart;
  final bool defaultReminderEnabled;

  @override
  State<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<TaskEditorDialog> {
  late final TextEditingController _titleController;
  late TaskCategory _category;
  DateTime? _dueAt;
  late bool _reminderEnabled;
  late TaskRecurrence _recurrence;
  String? _titleError;
  String? _dueAtError;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _category = task?.category ?? TaskCategory.personal;
    _dueAt = task?.dueAt;
    _reminderEnabled = task?.reminderEnabled ?? widget.defaultReminderEnabled;
    _recurrence = task?.recurrence ?? TaskRecurrence.none;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.task == null ? 'مهمة جديدة' : 'تعديل المهمة'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              maxLength: 80,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
              decoration: const InputDecoration(
                hintText: 'اكتب اسم المهمة',
                counterText: '',
              ).copyWith(errorText: _titleError),
            ),
            const SizedBox(height: 12),
            const Text(
              'التصنيف',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: TaskCategory.values
                  .map(
                    (category) => ChoiceChip(
                      label: Text(_categoryLabel(category)),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                      showCheckmark: false,
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TaskRecurrence>(
              initialValue: _recurrence,
              decoration: const InputDecoration(labelText: 'التكرار'),
              items: const [
                DropdownMenuItem(
                  value: TaskRecurrence.none,
                  child: Text('بدون تكرار'),
                ),
                DropdownMenuItem(
                  value: TaskRecurrence.daily,
                  child: Text('يوميًا'),
                ),
                DropdownMenuItem(
                  value: TaskRecurrence.weekly,
                  child: Text('أسبوعيًا'),
                ),
              ],
              onChanged: (recurrence) {
                if (recurrence != null) {
                  setState(() {
                    _recurrence = recurrence;
                    if (recurrence != TaskRecurrence.none && _dueAt == null) {
                      _dueAtError = 'حدد موعدًا لبدء تكرار المهمة.';
                    } else {
                      _dueAtError = null;
                    }
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _chooseDate,
                    icon: const Icon(Icons.calendar_today_rounded, size: 18),
                    label: Text(
                      _dueAt == null
                          ? 'تحديد التاريخ'
                          : 'التاريخ: ${MaterialLocalizations.of(context).formatMediumDate(_dueAt!)}',
                    ),
                  ),
                ),
                if (_dueAt != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'مسح الموعد',
                    onPressed: () => setState(() {
                      _dueAt = null;
                      _reminderEnabled = false;
                      _dueAtError = null;
                    }),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ],
            ),
            if (_dueAt != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _chooseTime,
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(
                  'الوقت: ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_dueAt!))}',
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('تذكير عند الموعد'),
                value: _reminderEnabled,
                onChanged: (value) => setState(() => _reminderEnabled = value),
              ),
            ],
            if (_dueAtError != null) ...[
              const SizedBox(height: 4),
              Text(
                _dueAtError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.task == null ? 'إضافة' : 'حفظ'),
        ),
      ],
    );
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day);
    final currentDueAt = _dueAt;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: currentDueAt != null && !currentDueAt.isBefore(firstDate)
          ? currentDueAt
          : now,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 10),
      calendarDelegate: AppCalendarDelegate(widget.weekStart),
    );
    if (selectedDate == null || !mounted) return;

    setState(() {
      _dueAt = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        currentDueAt?.hour ?? 9,
        currentDueAt?.minute ?? 0,
      );
      _dueAtError = null;
    });
  }

  Future<void> _chooseTime() async {
    final dueAt = _dueAt;
    if (dueAt == null) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(dueAt),
    );
    if (selectedTime == null || !mounted) return;

    setState(() {
      _dueAt = DateTime(
        dueAt.year,
        dueAt.month,
        dueAt.day,
        selectedTime.hour,
        selectedTime.minute,
      );
      _dueAtError = null;
    });
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'اكتب اسمًا للمهمة.');
      return;
    }

    final dueAt = _dueAt;
    if (dueAt != null && !dueAt.isAfter(DateTime.now())) {
      setState(() => _dueAtError = 'يجب أن يكون الموعد في المستقبل.');
      return;
    }
    if (_recurrence != TaskRecurrence.none && dueAt == null) {
      setState(() => _dueAtError = 'حدد موعدًا لبدء تكرار المهمة.');
      return;
    }
    if (_reminderEnabled && dueAt == null) {
      setState(() => _dueAtError = 'حدد موعدًا قبل تفعيل التذكير.');
      return;
    }
    setState(() => _dueAtError = null);

    Navigator.of(context).pop(
      TaskDraft(
        title: title,
        category: _category,
        dueAt: _dueAt,
        reminderEnabled: _reminderEnabled,
        recurrence: _recurrence,
      ),
    );
  }

  String _categoryLabel(TaskCategory category) {
    return switch (category) {
      TaskCategory.personal => 'شخصي',
      TaskCategory.work => 'عمل',
      TaskCategory.health => 'صحة',
    };
  }
}
