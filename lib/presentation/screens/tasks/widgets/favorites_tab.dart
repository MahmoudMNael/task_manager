import 'package:flutter/material.dart';
import 'package:task_manager/presentation/screens/tasks/widgets/tasks_list_view.dart';

class FavoritesTab extends StatelessWidget {
  const FavoritesTab({required this.onRefresh, super.key});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return TasksListView(
      isFavorite: true,
      onRefresh: onRefresh,
      onTaskChanged: onRefresh,
    );
  }
}
