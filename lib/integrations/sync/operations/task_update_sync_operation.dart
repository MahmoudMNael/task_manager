import 'dart:convert';

import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/data/services/tasks_api_service.dart';
import 'package:task_manager/integrations/sync/operations/sync_operation_handler.dart';

class TaskUpdateSyncOperation implements SyncOperationHandler {
  TaskUpdateSyncOperation({
    required TasksApiService api,
    required SessionStorageService sessionStorage,
  }) : _api = api,
       _sessionStorage = sessionStorage;

  final TasksApiService _api;
  final SessionStorageService _sessionStorage;

  @override
  String get operationType => 'task_update';

  @override
  Future<void> execute(SyncOperation operation) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.jwt.isEmpty) {
      throw StateError('JWT is required for task sync.');
    }

    final payload = jsonDecode(operation.payloadJson) as Map<String, Object?>;
    final id = _stringValue(payload['id']) ?? operation.entityKey;
    final title = _stringValue(payload['title']);
    final description = _stringValue(payload['description']);
    final dueDate = _dateTimeValue(payload['dueDate']);
    final priority = _stringValue(payload['priority']) ?? 'medium';
    final isCompleted = _boolValue(payload['isCompleted']);
    final deviceTimestamp =
        _dateTimeValue(payload['deviceTimestamp']) ?? DateTime.now();

    if (title == null || description == null || dueDate == null) {
      throw const FormatException('Invalid task payload');
    }

    await _api.updateTask(
      jwt: session.jwt,
      id: id,
      title: title,
      description: description,
      dueDate: dueDate,
      priority: priority,
      isCompleted: isCompleted,
      deviceTimestamp: deviceTimestamp,
    );
  }

  String? _stringValue(Object? value) {
    if (value == null) {
      return null;
    }

    final stringValue = value.toString().trim();
    return stringValue.isEmpty ? null : stringValue;
  }

  DateTime? _dateTimeValue(Object? value) {
    if (value is DateTime) {
      return value;
    }

    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) {
        return parsed;
      }

      final epoch = int.tryParse(value);
      if (epoch != null) {
        return DateTime.fromMillisecondsSinceEpoch(epoch);
      }
    }

    return null;
  }

  bool _boolValue(Object? value) {
    if (value is bool) {
      return value;
    }

    if (value is int) {
      return value != 0;
    }

    return false;
  }
}
