import 'dart:convert';

import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/data/services/tasks_api_service.dart';
import 'package:task_manager/integrations/sync/operations/sync_operation_handler.dart';

class TaskDeleteSyncOperation implements SyncOperationHandler {
  TaskDeleteSyncOperation({
    required TasksApiService api,
    required SessionStorageService sessionStorage,
  }) : _api = api,
       _sessionStorage = sessionStorage;

  final TasksApiService _api;
  final SessionStorageService _sessionStorage;

  @override
  String get operationType => 'task_delete';

  @override
  Future<void> execute(SyncOperation operation) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.jwt.isEmpty) {
      throw StateError('JWT is required for task sync.');
    }

    final payload = jsonDecode(operation.payloadJson) as Map<String, Object?>;
    final id = _stringValue(payload['id']) ?? operation.entityKey;
    final deviceTimestamp =
        _dateTimeValue(payload['deviceTimestamp']) ?? DateTime.now();

    await _api.deleteTask(
      jwt: session.jwt,
      id: id,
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
}
