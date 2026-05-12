import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager/presentation/providers/task_providers.dart';
import 'package:task_manager/presentation/screens/tasks/widgets/task_list_tile.dart';

class TasksListView extends ConsumerWidget {
  const TasksListView({
    required this.isFavorite,
    required this.onRefresh,
    required this.onTaskChanged,
    super.key,
  });

  final bool isFavorite;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onTaskChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksState = ref.watch(tasksUiProvider);
    final favoriteIds = ref.watch(taskFavoritesProvider).toSet();
    final tasks = isFavorite
        ? tasksState.tasks
              .where((task) => favoriteIds.contains(task.id))
              .toList()
        : tasksState.tasks;

    final emptyMessage = isFavorite
        ? 'No favorite tasks yet.'
        : 'No tasks yet. Pull to sync or add your first task.';

    if (tasksState.isLoading) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(
            height: 320,
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }

    if (tasks.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.65,
              child: Center(
                child: Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: tasks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final task = tasks[index];
          return TaskListTile(task: task, onTaskChanged: onTaskChanged);
        },
      ),
    );
  }
}
