import 'dart:convert';

import 'package:task_manager/core/utils/password_hasher.dart';
import 'package:task_manager/data/exceptions/auth_repository_exception.dart';
import 'package:task_manager/data/exceptions/duplicate_local_user_exception.dart';
import 'package:task_manager/data/exceptions/invalid_credentials_exception.dart';
import 'package:task_manager/data/models/local_user.dart';
import 'package:task_manager/data/models/sync_operation.dart';
import 'package:task_manager/data/services/auth_api_service.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/integrations/sync/sync_engine.dart';
import 'package:uuid/uuid.dart';

class SignupInput {
  const SignupInput({
    required this.fullName,
    required this.email,
    required this.studentId,
    required this.password,
    this.gender,
    this.academicLevel,
  });

  final String fullName;
  final String email;
  final String studentId;
  final String password;
  final String? gender;
  final String? academicLevel;
}

class SignupResult {
  const SignupResult({
    required this.message,
    required this.isSynced,
    required this.localUser,
  });

  final String message;
  final bool isSynced;
  final LocalUser localUser;
}

class LoginInput {
  const LoginInput({required this.email, required this.password});

  final String email;
  final String password;
}

class LoginResult {
  const LoginResult({
    required this.message,
    required this.hasJwt,
    required this.localUser,
  });

  final String message;
  final bool hasJwt;
  final LocalUser localUser;
}

class AuthRepository {
  AuthRepository._()
    : _database = LocalDatabaseService.instance,
      _sessionStorage = SessionStorageService.instance,
      _api = AuthApiService();

  static final AuthRepository instance = AuthRepository._();
  static final Uuid _uuid = Uuid();

  final LocalDatabaseService _database;
  final SessionStorageService _sessionStorage;
  final AuthApiService _api;

  Future<SignupResult> signup(SignupInput input) async {
    try {
      final now = DateTime.now();
      final normalizedEmail = input.email.trim().toLowerCase();
      final normalizedStudentId = input.studentId.trim();

      final existingUserByEmail = await _database.getUserByEmail(
        normalizedEmail,
      );
      if (existingUserByEmail != null) {
        throw DuplicateLocalUserException(
          'An account with this email already exists locally.',
        );
      }

      final existingUserByStudentId = await _database.getUserByStudentId(
        normalizedStudentId,
      );
      if (existingUserByStudentId != null) {
        throw DuplicateLocalUserException(
          'An account with this student ID already exists locally.',
        );
      }

      final passwordHash = PasswordHasher.hashPassword(input.password);
      final localUser = LocalUser(
        id: _uuid.v4(),
        fullName: input.fullName.trim(),
        email: normalizedEmail,
        studentId: normalizedStudentId,
        gender: input.gender,
        academicLevel: _parseAcademicLevel(input.academicLevel),
        passwordHash: passwordHash,
        syncStatus: 'pending',
        createdAt: now,
        updatedAt: now,
      );

      await _database.upsertUser(localUser);
      await _database.insertSyncOperation(
        SyncOperation(
          userId: localUser.id,
          operationType: 'signup',
          entityType: 'user',
          entityKey: localUser.id,
          payloadJson: jsonEncode({
            'id': localUser.id,
            'fullName': input.fullName,
            'email': input.email,
            'studentId': input.studentId,
            'gender': input.gender,
            'academicLevel': localUser.academicLevel,
            'passwordHash': passwordHash,
            'deviceTimestamp': now.toUtc().toIso8601String(),
          }),
          createdAt: now,
        ),
      );

      await _sessionStorage.saveSession(
        email: normalizedEmail,
        jwt: '',
        isAuthenticated: true,
        userId: localUser.id,
      );

      final processedOperations = await SyncEngine.instance
          .syncPendingOperations();

      if (processedOperations > 0) {
        return SignupResult(
          message: 'Account synced to the server and local data refreshed.',
          isSynced: true,
          localUser: localUser,
        );
      }

      return SignupResult(
        message: 'Account saved locally. Sync will start when online.',
        isSynced: false,
        localUser: localUser,
      );
    } on DuplicateLocalUserException {
      rethrow;
    } catch (error) {
      throw AuthRepositoryException('Signup failed. Please try again.');
    }
  }

  Future<LoginResult> login(LoginInput input) async {
    try {
      final normalizedEmail = input.email.trim().toLowerCase();
      final localUser = await _database.getUserByEmail(normalizedEmail);

      if (localUser == null) {
        throw InvalidCredentialsException(
          'No local account found for this email.',
        );
      }

      final isPasswordValid = PasswordHasher.verifyPassword(
        input.password,
        localUser.passwordHash,
      );

      if (!isPasswordValid) {
        throw InvalidCredentialsException('Email or password is incorrect.');
      }

      final remoteJwt = await _fetchJwtIfAvailable(
        email: normalizedEmail,
        passwordHash: localUser.passwordHash,
      );

      await _sessionStorage.saveSession(
        email: normalizedEmail,
        jwt: remoteJwt ?? '',
        isAuthenticated: true,
        userId: localUser.id,
      );

      if (remoteJwt != null && remoteJwt.isNotEmpty) {
        final processedOperations = await SyncEngine.instance
            .syncPendingOperations();

        if (processedOperations > 0) {
          return LoginResult(
            message: 'Logged in and synced your pending changes.',
            hasJwt: true,
            localUser: localUser,
          );
        }

        return LoginResult(
          message: 'Logged in successfully and authenticated on the server.',
          hasJwt: true,
          localUser: localUser,
        );
      }

      return LoginResult(
        message: 'Logged in locally. JWT will be fetched when online.',
        hasJwt: false,
        localUser: localUser,
      );
    } on InvalidCredentialsException {
      rethrow;
    } catch (error) {
      throw AuthRepositoryException('Login failed. Please try again.');
    }
  }

  int? _parseAcademicLevel(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }

    return int.tryParse(value);
  }

  Future<String?> _fetchJwtIfAvailable({
    required String email,
    required String passwordHash,
  }) async {
    try {
      final response = await _api.login(
        email: email,
        passwordHash: passwordHash,
      );
      final jwt = _extractJwt(response);
      return jwt?.isEmpty ?? true ? null : jwt;
    } catch (_) {
      return null;
    }
  }

  String? _extractJwt(Map<String, Object?> response) {
    final token = response['accessToken'];
    if (token is String) {
      return token;
    }

    return null;
  }
}
