import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager/data/models/local_task.dart';
import 'package:task_manager/data/repositories/task_repository.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/integrations/sync/sync_engine.dart';
import 'package:task_manager/presentation/providers/task_providers.dart';
import 'package:task_manager/presentation/screens/auth/login_screen.dart';
import 'package:task_manager/presentation/screens/profile/profile_screen.dart';
import 'package:task_manager/presentation/screens/tasks/widgets/favorites_tab.dart';
import 'package:task_manager/presentation/screens/tasks/widgets/tasks_tab.dart';

class MyTasksScreen extends ConsumerStatefulWidget {
  const MyTasksScreen({super.key});

  @override
  ConsumerState<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends ConsumerState<MyTasksScreen> {
  final LocalDatabaseService _database = LocalDatabaseService.instance;
  final TaskRepository _taskRepository = TaskRepository.instance;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _loadAuthenticatedTasks();
  }

  Future<void> _loadAuthenticatedTasks() async {
    final session = await SessionStorageService.instance.readSession();
    if (!mounted) {
      return;
    }

    if (session == null || !session.isAuthenticated || session.userId.isEmpty) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      return;
    }

    _userId = session.userId;
    await _refreshTasks();
  }

  Future<void> _refreshTasks() async {
    final currentUserId = _userId;
    if (currentUserId == null || currentUserId.isEmpty) {
      return;
    }

    final tasks = await _database.getTasksByUserId(currentUserId);
    if (!mounted) {
      return;
    }

    ref.read(tasksUiProvider.notifier).refreshTasks(tasks);
  }

  Future<void> _handleRefresh() async {
    final tasksController = ref.read(tasksUiProvider.notifier);
    tasksController.setSyncing(true);

    try {
      await SyncEngine.instance.syncPendingOperations();
      await _refreshTasks();
    } finally {
      tasksController.setSyncing(false);
    }
  }

  Future<void> _showAddTaskDialog() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    var selectedPriority = TaskPriority.medium;
    var selectedDueDate = DateTime.now().add(const Duration(days: 1));

    final created = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Task'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Task title',
                      hintText: 'Enter task title',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TaskPriority>(
                    initialValue: selectedPriority,
                    decoration: const InputDecoration(labelText: 'Priority'),
                    items: const [
                      DropdownMenuItem(
                        value: TaskPriority.low,
                        child: Text('Low'),
                      ),
                      DropdownMenuItem(
                        value: TaskPriority.medium,
                        child: Text('Medium'),
                      ),
                      DropdownMenuItem(
                        value: TaskPriority.high,
                        child: Text('High'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      setDialogState(() => selectedPriority = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Due Date'),
                    subtitle: Text(
                      '${selectedDueDate.year}-${selectedDueDate.month.toString().padLeft(2, '0')}-${selectedDueDate.day.toString().padLeft(2, '0')}',
                    ),
                    trailing: IconButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDueDate,
                          firstDate: DateTime.now().subtract(
                            const Duration(days: 365),
                          ),
                          lastDate: DateTime.now().add(
                            const Duration(days: 3650),
                          ),
                        );

                        if (picked != null) {
                          setDialogState(() {
                            selectedDueDate = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                            );
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_month),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = titleController.text.trim();
                    final description = descriptionController.text.trim();
                    if (title.isEmpty || description.isEmpty) {
                      return;
                    }
                    Navigator.of(context).pop(true);
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    if (created != true) {
      return;
    }

    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    if (title.isEmpty || description.isEmpty) {
      return;
    }

    await _taskRepository.createTask(
      title: title,
      description: description,
      dueDate: selectedDueDate,
      priority: selectedPriority,
      isCompleted: false,
    );

    await _refreshTasks();
  }

  Future<void> _logout() async {
    await SessionStorageService.instance.clearSession();
    if (!mounted) {
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _navigateToProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Tasks'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Tasks'),
              Tab(text: 'Favorites'),
            ],
          ),
          actions: [
            IconButton(
              onPressed: _navigateToProfile,
              icon: const Icon(Icons.person),
              tooltip: 'Profile',
            ),
            IconButton(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              tooltip: 'Logout',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showAddTaskDialog,
          icon: const Icon(Icons.add),
          label: const Text('Add Task'),
        ),
        body: TabBarView(
          children: [
            TasksTab(onRefresh: _handleRefresh),
            FavoritesTab(onRefresh: _handleRefresh),
          ],
        ),
      ),
    );
  }
}
