import 'package:flutter/material.dart';
import 'package:task_manager/data/models/local_task.dart';
import 'package:task_manager/presentation/screens/tasks/task_details_screen.dart';

class TaskListTile extends StatelessWidget {
  const TaskListTile({
    required this.task,
    required this.onTaskChanged,
    super.key,
  });

  final LocalTask task;
  final Future<void> Function() onTaskChanged;

  @override
  Widget build(BuildContext context) {
    final isCompleted = task.isCompleted;
    final colorScheme = Theme.of(context).colorScheme;
    final completedColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.62);
    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: isCompleted ? completedColor : colorScheme.onSurface,
      decoration: isCompleted
          ? TextDecoration.lineThrough
          : TextDecoration.none,
    );
    final subtitleStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: isCompleted ? completedColor : colorScheme.onSurfaceVariant,
      decoration: isCompleted
          ? TextDecoration.lineThrough
          : TextDecoration.none,
    );

    return Card(
      child: ListTile(
        leading: Icon(
          isCompleted ? Icons.check_circle : Icons.task_alt,
          color: isCompleted ? completedColor : colorScheme.primary,
        ),
        title: Text(task.title, style: titleStyle),
        subtitle: Text(
          '${task.priority.name.toUpperCase()}  |  Due: ${task.dueDate.day.toString().padLeft(2, '0')}-${task.dueDate.month.toString().padLeft(2, '0')}-${task.dueDate.year}',
          style: subtitleStyle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(context)
              .push(
                MaterialPageRoute<void>(
                  builder: (_) => TaskDetailsScreen(task: task),
                ),
              )
              .then((_) => onTaskChanged());
        },
      ),
    );
  }
}
