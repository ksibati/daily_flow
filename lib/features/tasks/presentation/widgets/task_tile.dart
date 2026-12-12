import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/task.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    required this.task,
    required this.onChanged,
    required this.onEdit,
    required this.onDelete,
    required this.onSnooze,
    super.key,
  });

  final Task task;
  final ValueChanged<bool> onChanged;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSnooze;

  @override
  Widget build(BuildContext context) {
    final colors = context.appPalette;
    final isOverdue =
        task.dueAt != null &&
        task.dueAt!.isBefore(DateTime.now()) &&
        !task.isCompleted;
    final categoryColor = switch (task.category) {
      TaskCategory.personal => colors.primary,
      TaskCategory.work => colors.warning,
      TaskCategory.health => colors.success,
    };

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: task.isCompleted ? 0.62 : 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: CheckboxListTile(
            value: task.isCompleted,
            onChanged: (value) => onChanged(value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: colors.success,
            checkColor: colors.background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 4,
            ),
            title: Text(
              task.title,
              style: TextStyle(
                color: colors.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                decoration: task.isCompleted
                    ? TextDecoration.lineThrough
                    : null,
                decorationColor: colors.muted,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: categoryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        _categoryLabel(task.category),
                        style: TextStyle(
                          color: categoryColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                if (task.recurrence != TaskRecurrence.none)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 15,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          task.recurrence == TaskRecurrence.daily
                              ? 'تتكرر يوميًا'
                              : 'تتكرر أسبوعيًا',
                          style: TextStyle(color: colors.primary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                if (isOverdue)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 15,
                          color: colors.danger,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'متأخرة',
                          style: TextStyle(
                            color: colors.danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (task.dueAt case final dueAt?) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: colors.muted,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'التاريخ: ${MaterialLocalizations.of(context).formatMediumDate(dueAt)}، '
                          'الوقت: ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(dueAt))}',
                          style: TextStyle(color: colors.muted, fontSize: 12),
                        ),
                      ),
                      if (task.reminderEnabled) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.notifications_active_outlined,
                          size: 15,
                          color: colors.primary,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
            secondary: PopupMenuButton<String>(
              tooltip: 'خيارات المهمة',
              onSelected: (action) {
                if (action == 'edit') onEdit();
                if (action == 'delete') onDelete();
                if (action == 'snooze') onSnooze();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'edit',
                  child: const ListTile(
                    leading: Icon(Icons.edit_outlined),
                    title: Text('تعديل'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: const ListTile(
                    leading: Icon(Icons.delete_outline_rounded),
                    title: Text('حذف'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (isOverdue)
                  const PopupMenuItem(
                    value: 'snooze',
                    child: ListTile(
                      leading: Icon(Icons.snooze_rounded),
                      title: Text('تأجيل إلى الغد'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
          ),
        ),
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
