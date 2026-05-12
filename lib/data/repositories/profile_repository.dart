import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:task_manager/data/models/local_user.dart';
import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/integrations/sync/sync_engine.dart';

class ProfileRepository {
  ProfileRepository._()
    : _database = LocalDatabaseService.instance,
      _sessionStorage = SessionStorageService.instance;

  static final ProfileRepository instance = ProfileRepository._();

  final LocalDatabaseService _database;
  final SessionStorageService _sessionStorage;

  Future<LocalUser> updateProfile({
    required String fullName,
    required int academicLevel,
    String? pickedImagePath,
  }) async {
    final session = await _sessionStorage.readSession();
    if (session == null || session.userId.isEmpty) {
      throw StateError('No authenticated user found.');
    }

    final user = await _database.getUserById(session.userId);
    if (user == null) {
      throw StateError('Local user not found.');
    }

    final now = DateTime.now();
    var profileImagePath = user.profileImagePath;
    String? imageToSync;

    if (pickedImagePath != null && pickedImagePath.isNotEmpty) {
      profileImagePath = await _persistProfileImage(
        userId: user.id,
        sourcePath: pickedImagePath,
      );
      imageToSync = profileImagePath;
    }

    await _database.updateUserById(user.id, {
      'full_name': fullName,
      'academic_level': academicLevel,
      'profile_image_path': profileImagePath,
      'sync_status': 'pending',
      'updated_at': now.millisecondsSinceEpoch,
    });

    await _database.insertSyncOperation(
      SyncOperation(
        userId: user.id,
        operationType: 'profile_update',
        entityType: 'user',
        entityKey: user.id,
        payloadJson: jsonEncode({
          'id': user.id,
          'fullName': fullName,
          'academicLevel': academicLevel,
          'profileImagePath': imageToSync,
          'deviceTimestamp': now.toUtc().toIso8601String(),
        }),
        createdAt: now,
      ),
    );

    await SyncEngine.instance.syncPendingOperations();

    return (await _database.getUserById(user.id)) ??
        user.copyWith(
          fullName: fullName,
          academicLevel: academicLevel,
          profileImagePath: profileImagePath,
          syncStatus: 'pending',
          updatedAt: now,
        );
  }

  Future<String> _persistProfileImage({
    required String userId,
    required String sourcePath,
  }) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw StateError('Selected image file does not exist.');
    }

    final appDocsDir = await getApplicationDocumentsDirectory();
    final profileImagesDir = Directory(
      path.join(appDocsDir.path, 'profile_images'),
    );
    if (!await profileImagesDir.exists()) {
      await profileImagesDir.create(recursive: true);
    }

    final extension = path.extension(sourcePath).toLowerCase();
    final safeExtension = extension.isEmpty ? '.jpg' : extension;
    final destinationPath = path.join(
      profileImagesDir.path,
      '$userId$safeExtension',
    );

    final copied = await sourceFile.copy(destinationPath);
    return copied.path;
  }
}
