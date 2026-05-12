import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as path;
import 'package:task_manager/core/config/app_config.dart';

class AuthApiService {
  AuthApiService({Dio? dio}) : _dio = dio ?? _createDio();

  final Dio _dio;

  static Dio _createDio() {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Content-Type': 'application/json'},
      ),
    );
  }

  Future<Map<String, Object?>> register({
    required String id,
    required String fullName,
    required String email,
    required String studentId,
    required String passwordHash,
    required DateTime deviceTimestamp,
    String? gender,
    int? academicLevel,
  }) async {
    final data = {
      'id': id,
      'fullName': fullName,
      'email': email,
      'studentId': studentId,
      'gender': gender,
      'academicLevel': academicLevel,
      'passwordHash': passwordHash,
      'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
    };

    // print(jsonEncode(data));

    final response = await _dio.post<Map<String, Object?>>(
      '/auth/register',
      data: data,
    );

    return response.data ?? <String, Object?>{};
  }

  Future<Map<String, Object?>> login({
    required String email,
    required String passwordHash,
  }) async {
    final response = await _dio.post<Map<String, Object?>>(
      '/auth/login',
      data: {'email': email, 'passwordHash': passwordHash},
    );

    return response.data ?? <String, Object?>{};
  }

  Future<Map<String, Object?>> fetchProfile({required String jwt}) async {
    final response = await _dio.get<Map<String, Object?>>(
      '/users/profile',
      options: Options(headers: {'Authorization': 'Bearer $jwt'}),
    );

    return response.data ?? <String, Object?>{};
  }

  Future<Map<String, Object?>> updateProfile({
    required String jwt,
    required String fullName,
    required int academicLevel,
    required DateTime deviceTimestamp,
    String? profileImagePath,
  }) async {
    final formData = FormData.fromMap({
      'fullName': fullName,
      'academicLevel': academicLevel,
      'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
    });

    if (profileImagePath != null && profileImagePath.isNotEmpty) {
      formData.files.add(
        MapEntry(
          'profileImage',
          await MultipartFile.fromFile(
            profileImagePath,
            filename: path.basename(profileImagePath),
          ),
        ),
      );
    }

    final response = await _dio.put<Map<String, Object?>>(
      '/users/profile',
      data: formData,
      options: Options(
        headers: {
          'Authorization': 'Bearer $jwt',
          'Content-Type': 'multipart/form-data',
        },
      ),
    );

    return response.data ?? <String, Object?>{};
  }

  Future<Uint8List> fetchProfileImageBytes({
    required String jwt,
    required String imageId,
  }) async {
    final response = await _dio.get<Object?>(
      '/files/images/$imageId',
      options: Options(
        headers: {'Authorization': 'Bearer $jwt'},
        responseType: ResponseType.bytes,
      ),
    );

    final data = response.data;
    if (data is Uint8List) {
      return data;
    }

    if (data is List<int>) {
      return Uint8List.fromList(data);
    }

    throw StateError('Unexpected image response format.');
  }
}
