import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:task_manager/data/models/local_task.dart';
import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/auth_api_service.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/data/services/tasks_api_service.dart';
import 'package:task_manager/integrations/sync/operations/profile_update_sync_operation.dart';
import 'package:task_manager/integrations/sync/operations/signup_sync_operation.dart';
import 'package:task_manager/integrations/sync/operations/sync_operation_handler.dart';
import 'package:task_manager/integrations/sync/operations/task_delete_sync_operation.dart';
import 'package:task_manager/integrations/sync/operations/task_sync_operation.dart';
import 'package:task_manager/integrations/sync/operations/task_update_sync_operation.dart';

class SyncEngine {
  SyncEngine._()
    : _database = LocalDatabaseService.instance,
      _api = AuthApiService(),
      _sessionStorage = SessionStorageService.instance,
      _connectivity = Connectivity();

  static final SyncEngine instance = SyncEngine._();

  final LocalDatabaseService _database;
  final AuthApiService _api;
  final SessionStorageService _sessionStorage;
  final Connectivity _connectivity;
  TasksApiService? _tasksApiInstance;
  Map<String, SyncOperationHandler>? _handlersInstance;

  TasksApiService get _tasksApi => _tasksApiInstance ??= TasksApiService();

  Map<String, SyncOperationHandler> get _handlers =>
      _handlersInstance ??= <String, SyncOperationHandler>{
        'signup': SignupSyncOperation(
          database: LocalDatabaseService.instance,
          api: AuthApiService(),
          sessionStorage: SessionStorageService.instance,
        ),
        'profile_update': ProfileUpdateSyncOperation(
          api: AuthApiService(),
          sessionStorage: SessionStorageService.instance,
          database: LocalDatabaseService.instance,
        ),
        'task_create': TaskSyncOperation(
          api: _tasksApi,
          sessionStorage: SessionStorageService.instance,
        ),
        'task_update': TaskUpdateSyncOperation(
          api: _tasksApi,
          sessionStorage: SessionStorageService.instance,
        ),
        'task_delete': TaskDeleteSyncOperation(
          api: _tasksApi,
          sessionStorage: SessionStorageService.instance,
        ),
        'task_upsert': TaskUpdateSyncOperation(
          api: _tasksApi,
          sessionStorage: SessionStorageService.instance,
        ),
      };

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isStarted = false;
  bool _isSyncing = false;

  Future<void> start() async {
    if (_isStarted) {
      return;
    }

    _isStarted = true;
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _handleConnectivityChange,
    );

    final currentConnectivity = await _connectivity.checkConnectivity();
    if (_hasConnection(currentConnectivity)) {
      unawaited(syncPendingOperations());
    }
  }

  Future<void> stop() async {
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _isStarted = false;
  }

  Future<int> syncPendingOperations() async {
    if (_isSyncing) {
      return 0;
    }

    final currentConnectivity = await _connectivity.checkConnectivity();
    if (!_hasConnection(currentConnectivity)) {
      return 0;
    }

    _isSyncing = true;
    var processedOperations = 0;

    try {
      // Process signup operations first (before JWT validation)
      // This allows new accounts to be created and authenticated
      processedOperations += await _processSignupOperationsFirst();

      final session = await _ensureJwtSession();
      if (session == null) {
        return processedOperations;
      }

      final userId = session.userId;
      if (userId.isEmpty) {
        return processedOperations;
      }

      final jwt = session.jwt;
      if (jwt.isEmpty) {
        return processedOperations;
      }

      final pendingOperations = await _database
          .getPendingSyncOperationsForUserId(userId);

      for (final operation in pendingOperations) {
        // Skip signup operations (already processed)
        if (operation.operationType == 'signup') {
          continue;
        }

        final latestConnectivity = await _connectivity.checkConnectivity();
        if (!_hasConnection(latestConnectivity)) {
          break;
        }

        if (operation.id == null) {
          continue;
        }

        try {
          final didSync = await _processOperation(operation);
          if (didSync) {
            await _database.deleteSyncOperation(operation.id!);
            processedOperations++;
          }
        } on DioException catch (error) {
          if (_shouldStopOnConnectivityFailure(error)) {
            break;
          }

          debugPrint('Sync failed for operation ${operation.id}: $error');
          break;
        } catch (error) {
          debugPrint('Sync failed for operation ${operation.id}: $error');
          break;
        }
      }

      await _refreshProfileFromApi(userId: userId, jwt: jwt);
      await _refreshTasksFromApi(userId: userId, jwt: jwt);
    } finally {
      _isSyncing = false;
    }

    return processedOperations;
  }

  Future<int> _processSignupOperationsFirst() async {
    var processedSignups = 0;

    // Get the local session to find any pending signup operations
    final session = await _sessionStorage.readSession();
    if (session == null || session.userId.isEmpty) {
      return 0;
    }

    try {
      final pendingSignups = await _database
          .getPendingSyncOperationsForUserId(session.userId)
          .then(
            (ops) => ops
                .where((op) => op.operationType == 'signup')
                .toList(growable: false),
          );

      for (final signupOp in pendingSignups) {
        final latestConnectivity = await _connectivity.checkConnectivity();
        if (!_hasConnection(latestConnectivity)) {
          break;
        }

        if (signupOp.id == null) {
          continue;
        }

        try {
          await _processOperation(signupOp);
          await _database.deleteSyncOperation(signupOp.id!);
          processedSignups++;
        } on DioException catch (error) {
          if (_shouldStopOnConnectivityFailure(error)) {
            break;
          }

          debugPrint('Signup sync failed for operation ${signupOp.id}: $error');
          break;
        } catch (error) {
          debugPrint('Signup sync failed for operation ${signupOp.id}: $error');
          break;
        }
      }
    } catch (error) {
      debugPrint('Error processing signup operations: $error');
    }

    return processedSignups;
  }

  Future<void> _handleConnectivityChange(
    List<ConnectivityResult> connectivityResults,
  ) async {
    if (!_hasConnection(connectivityResults)) {
      return;
    }

    await syncPendingOperations();
  }

  Future<bool> _processOperation(SyncOperation operation) async {
    final handler = _handlers[operation.operationType];

    if (handler == null) {
      debugPrint(
        'Skipping unsupported sync operation type: ${operation.operationType}',
      );
      return false;
    }

    await handler.execute(operation);
    return true;
  }

  Future<void> _refreshTasksFromApi({
    required String userId,
    required String jwt,
  }) async {
    final remoteTasks = await _tasksApi.fetchTasks(jwt: jwt);
    final parsedTasks = remoteTasks
        .map(_mapRemoteTask)
        .whereType<LocalTask>()
        .toList(growable: false);

    await _database.replaceTasksForUserId(userId, parsedTasks);
  }

  Future<void> _refreshProfileFromApi({
    required String userId,
    required String jwt,
  }) async {
    final localUser = await _database.getUserById(userId);
    if (localUser == null) {
      return;
    }

    final remoteProfile = await _api.fetchProfile(jwt: jwt);
    final fullName =
        _stringValue(remoteProfile['fullName']) ?? localUser.fullName;
    final academicLevel =
        _intValue(remoteProfile['academicLevel']) ?? localUser.academicLevel;
    final imageId = _stringValue(remoteProfile['ProfileImage']);

    var profileImagePath = localUser.profileImagePath;
    if (imageId != null) {
      try {
        final imageBytes = await _api.fetchProfileImageBytes(
          jwt: jwt,
          imageId: imageId,
        );
        profileImagePath = await _storeProfileImage(
          userId: userId,
          imageId: imageId,
          bytes: imageBytes,
          previousPath: localUser.profileImagePath,
        );
      } catch (error) {
        debugPrint('Failed to refresh profile image: $error');
      }
    }

    final now = DateTime.now();
    await _database.updateUserById(userId, {
      'full_name': fullName,
      'academic_level': academicLevel,
      'profile_image_path': profileImagePath,
      'sync_status': 'synced',
      'updated_at': now.millisecondsSinceEpoch,
      'last_synced_at': now.millisecondsSinceEpoch,
    });
  }

  Future<String> _storeProfileImage({
    required String userId,
    required String imageId,
    required List<int> bytes,
    String? previousPath,
  }) async {
    final appDocumentsDir = await getApplicationDocumentsDirectory();
    final profileImagesDir = Directory(
      path.join(appDocumentsDir.path, 'profile_images'),
    );
    if (!await profileImagesDir.exists()) {
      await profileImagesDir.create(recursive: true);
    }

    final imagePath = path.join(
      profileImagesDir.path,
      '${userId}_$imageId.jpg',
    );
    final file = File(imagePath);
    await file.writeAsBytes(bytes, flush: true);

    if (previousPath != null &&
        previousPath.isNotEmpty &&
        previousPath != imagePath) {
      final previousFile = File(previousPath);
      if (await previousFile.exists()) {
        await previousFile.delete();
      }
    }

    return imagePath;
  }

  Future<SessionSnapshot?> _ensureJwtSession() async {
    final session = await _sessionStorage.readSession();
    if (session == null || !session.isAuthenticated || session.userId.isEmpty) {
      return session;
    }

    if (session.jwt.isNotEmpty) {
      return session;
    }

    final localUser = await _database.getUserById(session.userId);
    if (localUser == null) {
      return session;
    }

    try {
      final response = await _api.login(
        email: localUser.email,
        passwordHash: localUser.passwordHash,
      );
      final jwt = _extractJwt(response);
      if (jwt == null || jwt.isEmpty) {
        return session;
      }

      await _sessionStorage.saveSession(
        email: session.email,
        jwt: jwt,
        isAuthenticated: session.isAuthenticated,
        userId: session.userId,
      );

      return SessionSnapshot(
        email: session.email,
        jwt: jwt,
        isAuthenticated: session.isAuthenticated,
        userId: session.userId,
      );
    } catch (_) {
      return session;
    }
  }

  LocalTask? _mapRemoteTask(Map<String, Object?> raw) {
    final id = _stringValue(raw['id']);
    final title = _stringValue(raw['title']);
    final description = _stringValue(raw['description']);
    final dueDate = _dateTimeValue(raw['dueDate'] ?? raw['due_date']);

    if (id == null || title == null || description == null || dueDate == null) {
      return null;
    }

    return LocalTask(
      id: id,
      title: title,
      description: description,
      dueDate: dueDate,
      priority: _taskPriority(raw['priority']),
      isCompleted: _boolValue(raw['isCompleted'] ?? raw['is_completed']),
    );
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
      final parsedDate = DateTime.tryParse(value);
      if (parsedDate != null) {
        return parsedDate;
      }

      final epoch = int.tryParse(value);
      if (epoch != null) {
        return DateTime.fromMillisecondsSinceEpoch(epoch);
      }
    }

    return null;
  }

  TaskPriority _taskPriority(Object? value) {
    final normalized = value?.toString().toLowerCase();
    switch (normalized) {
      case 'low':
        return TaskPriority.low;
      case 'high':
        return TaskPriority.high;
      case 'medium':
      default:
        return TaskPriority.medium;
    }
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

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }

  String? _extractJwt(Map<String, Object?> response) {
    final token = response['accessToken'];
    if (token is String) {
      return token;
    }

    return null;
  }

  bool _shouldStopOnConnectivityFailure(DioException error) {
    return error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout;
  }
}
