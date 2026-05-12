import 'package:flutter/material.dart';
import 'package:task_manager/presentation/screens/tasks/widgets/tasks_list_view.dart';

class TasksTab extends StatelessWidget {
  const TasksTab({required this.onRefresh, super.key});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return TasksListView(
      isFavorite: false,
      onRefresh: onRefresh,
      onTaskChanged: onRefresh,
    );
  }
}
