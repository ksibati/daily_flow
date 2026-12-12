enum TaskCategory { personal, work, health }

enum TaskRecurrence { none, daily, weekly }

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.category,
    this.isCompleted = false,
    this.dueAt,
    this.reminderEnabled = false,
    this.recurrence = TaskRecurrence.none,
    this.recurrenceGroupId,
  });

  final String id;
  final String title;
  final TaskCategory category;
  final bool isCompleted;
  final DateTime? dueAt;
  final bool reminderEnabled;
  final TaskRecurrence recurrence;
  final String? recurrenceGroupId;

  Task copyWith({
    String? title,
    TaskCategory? category,
    bool? isCompleted,
    DateTime? dueAt,
    bool clearDueAt = false,
    bool? reminderEnabled,
    TaskRecurrence? recurrence,
    String? recurrenceGroupId,
    bool clearRecurrenceGroupId = false,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      dueAt: clearDueAt ? null : dueAt ?? this.dueAt,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      recurrence: recurrence ?? this.recurrence,
      recurrenceGroupId: clearRecurrenceGroupId
          ? null
          : recurrenceGroupId ?? this.recurrenceGroupId,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'category': category.name,
    'isCompleted': isCompleted,
    'dueAt': dueAt?.toIso8601String(),
    'reminderEnabled': reminderEnabled,
    'recurrence': recurrence.name,
    'recurrenceGroupId': recurrenceGroupId,
  };

  factory Task.fromJson(Map<String, Object?> json) {
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      category: TaskCategory.values.byName(json['category'] as String),
      isCompleted: json['isCompleted'] as bool? ?? false,
      dueAt: json['dueAt'] == null
          ? null
          : DateTime.parse(json['dueAt'] as String),
      reminderEnabled: json['reminderEnabled'] as bool? ?? false,
      recurrence: json['recurrence'] == null
          ? TaskRecurrence.none
          : TaskRecurrence.values.byName(json['recurrence'] as String),
      recurrenceGroupId: json['recurrenceGroupId'] as String?,
    );
  }
}

class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.category,
    this.dueAt,
    this.reminderEnabled = false,
    this.recurrence = TaskRecurrence.none,
  });

  final String title;
  final TaskCategory category;
  final DateTime? dueAt;
  final bool reminderEnabled;
  final TaskRecurrence recurrence;
}
