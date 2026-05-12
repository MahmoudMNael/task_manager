import 'dart:convert';

import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/auth_api_service.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/integrations/sync/operations/sync_operation_handler.dart';

class ProfileUpdateSyncOperation implements SyncOperationHandler {
  ProfileUpdateSyncOperation({
    required AuthApiService api,
    required SessionStorageService sessionStorage,
    required LocalDatabaseService database,
  }) : _api = api,
       _sessionStorage = sessionStorage,
       _database = database;

  final AuthApiService _api;
  final SessionStorageService _sessionStorage;
  final LocalDatabaseService _database;

  @override
  String get operationType => 'profile_update';

  @override
  Future<void> execute(SyncOperation operation) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.jwt.isEmpty) {
      throw StateError('JWT is required for profile sync.');
    }

    final payload = jsonDecode(operation.payloadJson) as Map<String, Object?>;
    final fullName = _stringValue(payload['fullName']);
    final academicLevel = _intValue(payload['academicLevel']);
    final profileImagePath = _stringValue(payload['profileImagePath']);
    final deviceTimestamp =
        _dateTimeValue(payload['deviceTimestamp']) ?? DateTime.now();

    if (fullName == null || academicLevel == null) {
      throw const FormatException('Invalid profile update payload');
    }

    await _api.updateProfile(
      jwt: session.jwt,
      fullName: fullName,
      academicLevel: academicLevel,
      deviceTimestamp: deviceTimestamp,
      profileImagePath: profileImagePath,
    );

    final now = DateTime.now();
    await _database.updateUserById(operation.entityKey, {
      'full_name': fullName,
      'academic_level': academicLevel,
      'sync_status': 'synced',
      'updated_at': now.millisecondsSinceEpoch,
      'last_synced_at': now.millisecondsSinceEpoch,
    });
  }

  String? _stringValue(Object? value) {
    if (value == null) {
      return null;
    }

    final stringValue = value.toString().trim();
    return stringValue.isEmpty ? null : stringValue;
  }

  int? _intValue(Object? value) {
    if (value is int) {
      return value;
    }

    if (value is String) {
      return int.tryParse(value);
    }

    if (value is num) {
      return value.toInt();
    }

    return null;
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
