import 'dart:convert';

import 'package:task_manager/data/models/local_user.dart';
import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/auth_api_service.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/integrations/sync/operations/sync_operation_handler.dart';

class SignupSyncOperation implements SyncOperationHandler {
  SignupSyncOperation({
    required LocalDatabaseService database,
    required AuthApiService api,
    required SessionStorageService sessionStorage,
  }) : _database = database,
       _api = api,
       _sessionStorage = sessionStorage;

  final LocalDatabaseService _database;
  final AuthApiService _api;
  final SessionStorageService _sessionStorage;

  @override
  String get operationType => 'signup';

  @override
  Future<void> execute(SyncOperation operation) async {
    final payload = jsonDecode(operation.payloadJson) as Map<String, Object?>;
    final userId = _stringValue(payload['id']) ?? operation.entityKey;
    final email = _stringValue(payload['email']);
    final fullName = _stringValue(payload['fullName']);
    final studentId = _stringValue(payload['studentId']);
    final passwordHash = _stringValue(payload['passwordHash']);
    final gender = _stringValue(payload['gender']);
    final academicLevel = _intValue(payload['academicLevel']);
    final deviceTimestamp =
        _dateTimeValue(payload['deviceTimestamp']) ?? DateTime.now();

    if (email == null ||
        fullName == null ||
        studentId == null ||
        passwordHash == null) {
      throw const FormatException('Invalid signup payload');
    }

    final existingUser =
        await _database.getUserById(userId) ??
        LocalUser(
          id: userId,
          fullName: fullName,
          email: email,
          studentId: studentId,
          gender: gender,
          academicLevel: academicLevel,
          passwordHash: passwordHash,
          syncStatus: 'pending',
          createdAt: deviceTimestamp,
          updatedAt: deviceTimestamp,
        );

    final registerResponse = await _api.register(
      id: userId,
      fullName: fullName,
      email: email,
      studentId: studentId,
      passwordHash: passwordHash,
      deviceTimestamp: deviceTimestamp,
      gender: gender,
      academicLevel: academicLevel,
    );

    var jwt = _extractJwt(registerResponse);
    if (jwt == null || jwt.isEmpty) {
      final loginResponse = await _api.login(
        email: email,
        passwordHash: passwordHash,
      );
      jwt = _extractJwt(loginResponse);

      if (jwt != null && jwt.isNotEmpty) {
        await _sessionStorage.saveSession(
          email: email,
          jwt: jwt,
          isAuthenticated: true,
          userId: userId,
        );
      }
    } else {
      await _sessionStorage.saveSession(
        email: email,
        jwt: jwt,
        isAuthenticated: true,
        userId: userId,
      );
    }

    final activeJwt =
        jwt ?? (await _reauthenticate(userId, email, passwordHash));

    Map<String, Object?> remoteProfile = registerResponse;
    if (activeJwt != null && activeJwt.isNotEmpty) {
      remoteProfile = await _api.fetchProfile(jwt: activeJwt);
    }

    final refreshedUser = existingUser.copyWith(
      fullName:
          _stringValue(remoteProfile['fullName']) ??
          _stringValue(remoteProfile['name']) ??
          existingUser.fullName,
      gender: _stringValue(remoteProfile['gender']) ?? existingUser.gender,
      academicLevel:
          _intValue(remoteProfile['academicLevel']) ??
          existingUser.academicLevel,
      syncStatus: 'synced',
      updatedAt: DateTime.now(),
      lastSyncedAt: DateTime.now(),
    );

    await _database.upsertUser(refreshedUser);
  }

  Future<String?> _reauthenticate(
    String userId,
    String email,
    String passwordHash,
  ) async {
    final response = await _api.login(email: email, passwordHash: passwordHash);
    final jwt = _extractJwt(response);

    if (jwt != null && jwt.isNotEmpty) {
      await _sessionStorage.saveSession(
        email: email,
        jwt: jwt,
        isAuthenticated: true,
        userId: userId,
      );
    }

    return jwt;
  }

  String? _extractJwt(Map<String, Object?> response) {
    final token = response['accessToken'];
    if (token is String) {
      return token;
    }

    return null;
  }

  String? _stringValue(Object? value) {
    if (value == null) {
      return null;
    }

    final stringValue = value.toString();
    return stringValue.isEmpty ? null : stringValue;
  }

  int? _intValue(Object? value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value);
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

      final epochValue = int.tryParse(value);
      if (epochValue != null) {
        return DateTime.fromMillisecondsSinceEpoch(epochValue);
      }
    }

    return null;
  }
}
