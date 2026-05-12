enum TaskPriority { low, medium, high }

class LocalTask {
  const LocalTask({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.priority,
    required this.isCompleted,
  });

  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final TaskPriority priority;
  final bool isCompleted;

  factory LocalTask.fromMap(Map<String, Object?> map) {
    return LocalTask(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      dueDate: _fromEpoch(map['due_date']) ?? DateTime.now(),
      priority: _taskPriorityFromString(map['priority'] as String?),
      isCompleted: _fromBool(map['is_completed']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'due_date': dueDate.millisecondsSinceEpoch,
      'priority': priority.name,
      'is_completed': isCompleted ? 1 : 0,
    };
  }

  LocalTask copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? dueDate,
    TaskPriority? priority,
    bool? isCompleted,
  }) {
    return LocalTask(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  static DateTime? _fromEpoch(Object? value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) {
        return DateTime.fromMillisecondsSinceEpoch(parsed);
      }
    }

    return null;
  }

  static TaskPriority _taskPriorityFromString(String? value) {
    switch (value) {
      case 'low':
        return TaskPriority.low;
      case 'high':
        return TaskPriority.high;
      case 'medium':
      default:
        return TaskPriority.medium;
    }
  }

  static bool _fromBool(Object? value) {
    if (value is bool) {
      return value;
    }

    if (value is int) {
      return value != 0;
    }

    return false;
  }
}
