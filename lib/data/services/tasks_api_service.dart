import 'package:dio/dio.dart';
import 'package:task_manager/core/config/app_config.dart';

class TasksApiService {
  TasksApiService({Dio? dio}) : _dio = dio ?? _createDio();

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

  Future<List<Map<String, Object?>>> fetchTasks({required String jwt}) async {
    final response = await _dio.get<Object?>(
      '/tasks',
      options: Options(headers: {'Authorization': 'Bearer $jwt'}),
    );

    final data = response.data;

    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => item.cast<String, Object?>())
          .toList(growable: false);
    }

    return const [];
  }

  Future<Map<String, Object?>> createTask({
    required String jwt,
    required String id,
    required String title,
    required String description,
    required DateTime dueDate,
    required String priority,
    required bool isCompleted,
    required DateTime deviceTimestamp,
  }) async {
    final response = await _dio.post<Map<String, Object?>>(
      '/tasks',
      data: {
        'id': id,
        'title': title,
        'description': description,
        'dueDate': dueDate.toUtc().toIso8601String(),
        'priority': priority,
        'isCompleted': isCompleted,
        'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
      },
      options: Options(headers: {'Authorization': 'Bearer $jwt'}),
    );

    return response.data ?? <String, Object?>{};
  }

  Future<Map<String, Object?>> updateTask({
    required String jwt,
    required String id,
    required String title,
    required String description,
    required DateTime dueDate,
    required String priority,
    required bool isCompleted,
    required DateTime deviceTimestamp,
  }) async {
    final response = await _dio.put<Map<String, Object?>>(
      '/tasks/$id',
      data: {
        'id': id,
        'taskTitle': title,
        'description': description,
        'dueDate': dueDate.toUtc().toIso8601String(),
        'priority': priority,
        'isCompleted': isCompleted,
        'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
      },
      options: Options(headers: {'Authorization': 'Bearer $jwt'}),
    );

    return response.data ?? <String, Object?>{};
  }

  Future<Map<String, Object?>> deleteTask({
    required String jwt,
    required String id,
    required DateTime deviceTimestamp,
  }) async {
    final response = await _dio.delete<Map<String, Object?>>(
      '/tasks/$id',
      data: {
        'id': id,
        'deviceTimestamp': deviceTimestamp.toUtc().toIso8601String(),
      },
      options: Options(headers: {'Authorization': 'Bearer $jwt'}),
    );

    return response.data ?? <String, Object?>{};
  }
}
