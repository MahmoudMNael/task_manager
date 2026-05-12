import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager/data/models/local_task.dart';

class TasksUiState {
  const TasksUiState({
    required this.tasks,
    required this.isLoading,
    required this.isSyncing,
  });

  final List<LocalTask> tasks;
  final bool isLoading;
  final bool isSyncing;

  TasksUiState copyWith({
    List<LocalTask>? tasks,
    bool? isLoading,
    bool? isSyncing,
  }) {
    return TasksUiState(
      tasks: tasks ?? this.tasks,
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
    );
  }
}

class TasksUiController extends StateNotifier<TasksUiState> {
  TasksUiController()
    : super(const TasksUiState(tasks: [], isLoading: true, isSyncing: false));

  void setTasks(List<LocalTask> tasks) {
    state = state.copyWith(tasks: tasks, isLoading: false);
  }

  void setLoading(bool value) {
    state = state.copyWith(isLoading: value);
  }

  void setSyncing(bool value) {
    state = state.copyWith(isSyncing: value);
  }

  void refreshTasks(List<LocalTask> tasks) {
    state = state.copyWith(tasks: tasks, isLoading: false, isSyncing: false);
  }
}

final tasksUiProvider = StateNotifierProvider<TasksUiController, TasksUiState>(
  (ref) => TasksUiController(),
);

class TaskFavoritesController extends StateNotifier<List<String>> {
  TaskFavoritesController() : super(const []);

  bool isFavorite(String taskId) {
    return state.contains(taskId);
  }

  void setFavorite(String taskId) {
    if (state.contains(taskId)) {
      return;
    }

    state = [...state, taskId];
  }

  void removeFavorite(String taskId) {
    state = state.where((favoriteId) => favoriteId != taskId).toList();
  }

  void toggleFavorite(String taskId) {
    if (isFavorite(taskId)) {
      removeFavorite(taskId);
      return;
    }

    setFavorite(taskId);
  }

  List<String> getFavoriteTaskIds() {
    return List<String>.unmodifiable(state);
  }

  List<LocalTask> getFavoriteTasks(List<LocalTask> tasks) {
    final favoriteIds = getFavoriteTaskIds().toSet();
    return tasks.where((task) => favoriteIds.contains(task.id)).toList();
  }
}

final taskFavoritesProvider =
    StateNotifierProvider<TaskFavoritesController, List<String>>(
      (ref) => TaskFavoritesController(),
    );
