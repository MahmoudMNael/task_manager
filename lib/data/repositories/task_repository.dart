import 'dart:convert';

import 'package:task_manager/data/models/local_task.dart';
import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/integrations/sync/sync_engine.dart';

class TaskRepository {
  TaskRepository._()
    : _database = LocalDatabaseService.instance,
      _sessionStorage = SessionStorageService.instance;

  static final TaskRepository instance = TaskRepository._();

  final LocalDatabaseService _database;
  final SessionStorageService _sessionStorage;

  Future<LocalTask> createTask({
    required String title,
    required String description,
    required DateTime dueDate,
    required TaskPriority priority,
    required bool isCompleted,
  }) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.userId.isEmpty) {
      throw StateError('No authenticated user found.');
    }

    final now = DateTime.now();
    final task = LocalTask(
      id: _database.generateUuid(),
      title: title,
      description: description,
      dueDate: dueDate,
      priority: priority,
      isCompleted: isCompleted,
    );

    await _database.insertTask(userId: session.userId, task: task);
    await _enqueueTaskOperation(
      userId: session.userId,
      operationType: 'task_create',
      task: task,
      deviceTimestamp: now,
    );

    await SyncEngine.instance.syncPendingOperations();
    return task;
  }

  Future<LocalTask> updateTask(LocalTask task) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.userId.isEmpty) {
      throw StateError('No authenticated user found.');
    }

    await _database.updateTask(task);
    await _enqueueTaskOperation(
      userId: session.userId,
      operationType: 'task_update',
      task: task,
      deviceTimestamp: DateTime.now(),
    );

    await SyncEngine.instance.syncPendingOperations();
    return task;
  }

  Future<void> deleteTask(String taskId) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.userId.isEmpty) {
      throw StateError('No authenticated user found.');
    }

    await _database.deleteTask(taskId);
    await _database.insertSyncOperation(
      SyncOperation(
        userId: session.userId,
        operationType: 'task_delete',
        entityType: 'task',
        entityKey: taskId,
        payloadJson: jsonEncode({
          'id': taskId,
          'deviceTimestamp': DateTime.now().toUtc().toIso8601String(),
        }),
        createdAt: DateTime.now(),
      ),
    );

    await SyncEngine.instance.syncPendingOperations();
  }

  Future<void> _enqueueTaskOperation({
    required String userId,
    required String operationType,
    required LocalTask task,
    required DateTime deviceTimestamp,
  }) async {
    await _database.insertSyncOperation(
      SyncOperation(
        userId: userId,
        operationType: operationType,
        entityType: 'task',
        entityKey: task.id,
        payloadJson: jsonEncode({
          'id': task.id,
          'title': task.title,
          'description': task.description,
          'dueDate': task.dueDate.toUtc().toIso8601String(),
          'priority': task.priority.name,
          'isCompleted': task.isCompleted,
          'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
        }),
        createdAt: DateTime.now(),
      ),
    );
  }
}
