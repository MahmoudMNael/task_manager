import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:task_manager/data/models/local_task.dart';
import 'package:task_manager/data/repositories/task_repository.dart';
import 'package:task_manager/presentation/providers/task_providers.dart';

class TaskDetailsScreen extends ConsumerStatefulWidget {
  const TaskDetailsScreen({required this.task, super.key});

  final LocalTask task;

  @override
  ConsumerState<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends ConsumerState<TaskDetailsScreen> {
  final TaskRepository _taskRepository = TaskRepository.instance;

  late LocalTask _task;

  @override
  void initState() {
    super.initState();
    _task = widget.task;
  }

  Future<void> _editTask() async {
    final titleController = TextEditingController(text: _task.title);
    final descriptionController = TextEditingController(
      text: _task.description,
    );
    var selectedPriority = _task.priority;
    var selectedDueDate = _task.dueDate;

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Task'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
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
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldSave != true) {
      return;
    }

    final updatedTask = _task.copyWith(
      title: titleController.text.trim(),
      description: descriptionController.text.trim(),
      priority: selectedPriority,
      dueDate: selectedDueDate,
    );

    await _taskRepository.updateTask(updatedTask);

    if (!mounted) {
      return;
    }

    setState(() => _task = updatedTask);
  }

  Future<void> _toggleCompletion() async {
    final updatedTask = _task.copyWith(isCompleted: !_task.isCompleted);
    await _taskRepository.updateTask(updatedTask);

    if (!mounted) {
      return;
    }

    setState(() => _task = updatedTask);
  }

  void _toggleFavorite() {
    ref.read(taskFavoritesProvider.notifier).toggleFavorite(_task.id);
  }

  Future<void> _deleteTask() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Task'),
          content: const Text(
            'Are you sure you want to delete this task? as this action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) {
      return;
    }

    await _taskRepository.deleteTask(_task.id);

    if (!mounted) {
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = _task.isCompleted;
    final isFavorite = ref.watch(taskFavoritesProvider).contains(_task.id);
    final _now = DateTime.now();
    final _today = DateTime(_now.year, _now.month, _now.day);
    final _dueDateOnly = DateTime(
      _task.dueDate.year,
      _task.dueDate.month,
      _task.dueDate.day,
    );
    final _remainingDays = _dueDateOnly.difference(_today).inDays;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Details'),
        actions: [
          IconButton(
            onPressed: _toggleFavorite,
            icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
            tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
          ),
          IconButton(
            onPressed: _editTask,
            icon: const Icon(Icons.edit),
            tooltip: 'Edit',
          ),
          IconButton(
            onPressed: _deleteTask,
            icon: const Icon(Icons.delete),
            tooltip: 'Delete',
          ),
          IconButton(
            onPressed: _toggleCompletion,
            icon: Icon(isCompleted ? Icons.undo : Icons.check_circle),
            tooltip: isCompleted ? 'Mark as not complete' : 'Mark as complete',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _task.title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(),
            ),
            const SizedBox(height: 12),
            Text(
              _task.description,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(),
            ),
            const SizedBox(height: 36),
            Text(
              'Priority: ${_task.priority.name.toUpperCase()}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Completed: ${_task.isCompleted ? 'Yes' : 'No'}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Due Date: ${_task.dueDate.day.toString().padLeft(2, '0')}-${_task.dueDate.month.toString().padLeft(2, '0')}-${_task.dueDate.year}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Current Date: ${_today.day.toString().padLeft(2, '0')}-${_today.month.toString().padLeft(2, '0')}-${_today.year}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Remaining Days: $_remainingDays days',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
