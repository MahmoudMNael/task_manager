import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:task_manager/data/models/local_task.dart';
import 'package:task_manager/data/models/local_user.dart';
import 'package:task_manager/data/models/sync_operation.dart';
import 'package:uuid/uuid.dart';

class LocalDatabaseService {
  LocalDatabaseService._();

  static final LocalDatabaseService instance = LocalDatabaseService._();
  static final Uuid _uuid = Uuid();

  static const String _databaseName = 'task_manager.db';
  static const int _databaseVersion = 7;

  static const String usersTable = 'users';
  static const String syncOperationsTable = 'sync_operations';
  static const String tasksTable = 'tasks';

  Database? _database;

  Future<Database> get database async {
    final existingDatabase = _database;
    if (existingDatabase != null) {
      return existingDatabase;
    }

    final openedDatabase = await _openDatabase();
    _database = openedDatabase;
    return openedDatabase;
  }

  Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = path.join(databasesPath, _databaseName);

    return openDatabase(
      dbPath,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $usersTable (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        student_id TEXT NOT NULL UNIQUE,
        gender TEXT,
        academic_level INTEGER,
        profile_image_path TEXT,
        password_hash TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at INTEGER,
        updated_at INTEGER,
        last_synced_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE $syncOperationsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT,
        operation_type TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_key TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        created_at INTEGER
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_sync_operations_status ON $syncOperationsTable(status)',
    );

    await db.execute('''
      CREATE TABLE $tasksTable (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        due_date INTEGER NOT NULL,
        priority TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('CREATE INDEX idx_tasks_user_id ON $tasksTable(user_id)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 4) {
      await db.transaction((txn) async {
        final existingUsers = await txn.query(usersTable);
        final existingSyncOperations = await txn.query(syncOperationsTable);

        await txn.execute(
          'ALTER TABLE $usersTable RENAME TO ${usersTable}_old',
        );
        await txn.execute(
          'ALTER TABLE $syncOperationsTable RENAME TO ${syncOperationsTable}_old',
        );

        await txn.execute('''
          CREATE TABLE $usersTable (
            id TEXT PRIMARY KEY,
            full_name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            student_id TEXT NOT NULL UNIQUE,
            gender TEXT,
            academic_level INTEGER,
            profile_image_path TEXT,
            password_hash TEXT NOT NULL,
            sync_status TEXT NOT NULL DEFAULT 'pending',
            created_at INTEGER,
            updated_at INTEGER,
            last_synced_at INTEGER
          )
        ''');

        await txn.execute('''
          CREATE TABLE $syncOperationsTable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT,
            operation_type TEXT NOT NULL,
            entity_type TEXT NOT NULL,
            entity_key TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            created_at INTEGER
          )
        ''');

        for (final row in existingUsers) {
          final migratedId =
              _stringValue(row['id']) ??
              _stringValue(row['local_uuid']) ??
              _uuid.v4();
          await txn.insert(usersTable, {
            'id': migratedId,
            'full_name': row['full_name'],
            'email': row['email'],
            'student_id': row['student_id'],
            'gender': row['gender'],
            'academic_level': _toInt(row['academic_level']),
            'profile_image_path': row['profile_image_path'],
            'password_hash': row['password_hash'],
            'sync_status': row['sync_status'] ?? 'pending',
            'created_at': row['created_at'],
            'updated_at': row['updated_at'],
            'last_synced_at': row['last_synced_at'],
          });
        }

        for (final row in existingSyncOperations) {
          await txn.insert(syncOperationsTable, {
            'user_id': _inferSyncOperationUserId(row['payload_json']),
            'operation_type': row['operation_type'],
            'entity_type': row['entity_type'],
            'entity_key': row['entity_key'],
            'payload_json': row['payload_json'],
            'status': row['status'] ?? 'pending',
            'created_at': row['created_at'],
          });
        }

        await txn.execute('DROP TABLE ${usersTable}_old');
        await txn.execute('DROP TABLE ${syncOperationsTable}_old');
      });
    }

    if (oldVersion < 5) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $tasksTable (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          title TEXT NOT NULL,
          description TEXT NOT NULL,
          due_date INTEGER NOT NULL,
          priority TEXT NOT NULL,
          is_completed INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_tasks_user_id ON $tasksTable(user_id)',
      );
    }

    if (oldVersion < 6) {
      await db.transaction((txn) async {
        final existingTasks = await txn.query(tasksTable);

        await txn.execute(
          'ALTER TABLE $tasksTable RENAME TO ${tasksTable}_old',
        );

        await txn.execute('''
          CREATE TABLE $tasksTable (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            title TEXT NOT NULL,
            description TEXT NOT NULL,
            due_date INTEGER NOT NULL,
            priority TEXT NOT NULL,
            is_completed INTEGER NOT NULL DEFAULT 0
          )
        ''');

        for (final row in existingTasks) {
          await txn.insert(tasksTable, {
            'id': _stringValue(row['id']) ?? _uuid.v4(),
            'user_id': _stringValue(row['user_id']) ?? '',
            'title': _stringValue(row['title']) ?? 'Untitled Task',
            'description': _stringValue(row['description']) ?? '',
            'due_date':
                _toInt(row['due_date']) ??
                DateTime.now().millisecondsSinceEpoch,
            'priority': _stringValue(row['priority']) ?? 'medium',
            'is_completed': _toInt(row['is_completed']) ?? 0,
          });
        }

        await txn.execute(
          'CREATE INDEX IF NOT EXISTS idx_tasks_user_id ON $tasksTable(user_id)',
        );
        await txn.execute('DROP TABLE ${tasksTable}_old');
      });
    }

    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE $usersTable ADD COLUMN profile_image_path TEXT',
      );
    }
  }

  Future<int> upsertUser(LocalUser user) async {
    final db = await database;
    return db.insert(
      usersTable,
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<LocalUser?> getUserByEmail(String email) async {
    final db = await database;
    final rows = await db.query(
      usersTable,
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return LocalUser.fromMap(rows.first);
  }

  Future<LocalUser?> getUserByStudentId(String studentId) async {
    final db = await database;
    final rows = await db.query(
      usersTable,
      where: 'student_id = ?',
      whereArgs: [studentId],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return LocalUser.fromMap(rows.first);
  }

  Future<LocalUser?> getUserById(String id) async {
    final db = await database;
    final rows = await db.query(
      usersTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return LocalUser.fromMap(rows.first);
  }

  Future<int> updateUserByEmail(
    String email,
    Map<String, Object?> values,
  ) async {
    final db = await database;
    return db.update(
      usersTable,
      values,
      where: 'email = ?',
      whereArgs: [email],
    );
  }

  Future<int> updateUserById(String id, Map<String, Object?> values) async {
    final db = await database;
    return db.update(usersTable, values, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertSyncOperation(SyncOperation operation) async {
    final db = await database;
    return db.insert(syncOperationsTable, operation.toMap());
  }

  String generateUuid() => _uuid.v4();

  Future<List<SyncOperation>> getPendingSyncOperationsForUserId(
    String userId,
  ) async {
    final db = await database;
    final rows = await db.query(
      syncOperationsTable,
      where: 'status = ? AND user_id = ?',
      whereArgs: ['pending', userId],
      orderBy: 'created_at ASC',
    );

    return rows.map(SyncOperation.fromMap).toList(growable: false);
  }

  Future<int> deleteSyncOperation(int id) async {
    final db = await database;
    return db.delete(syncOperationsTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertTask({
    required String userId,
    required LocalTask task,
  }) async {
    final db = await database;
    return db.insert(tasksTable, {...task.toMap(), 'user_id': userId});
  }

  Future<int> updateTask(LocalTask task) async {
    final db = await database;
    return db.update(
      tasksTable,
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<int> deleteTask(String taskId) async {
    final db = await database;
    return db.delete(tasksTable, where: 'id = ?', whereArgs: [taskId]);
  }

  Future<List<LocalTask>> getTasksByUserId(String userId) async {
    final db = await database;
    final rows = await db.query(
      tasksTable,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'is_completed ASC, due_date ASC',
    );

    return rows.map(LocalTask.fromMap).toList(growable: false);
  }

  Future<void> replaceTasksForUserId(
    String userId,
    List<LocalTask> tasks,
  ) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete(tasksTable, where: 'user_id = ?', whereArgs: [userId]);

      for (final task in tasks) {
        await txn.insert(tasksTable, {
          ...task.toMap(),
          'user_id': userId,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  int? _toInt(Object? value) {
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

  String? _stringValue(Object? value) {
    if (value == null) {
      return null;
    }

    return value.toString();
  }

  String? _inferSyncOperationUserId(Object? payloadJson) {
    if (payloadJson is! String || payloadJson.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(payloadJson);
      if (decoded is Map<String, dynamic>) {
        final userId = decoded['id'];
        return userId?.toString();
      }
    } catch (_) {
      return null;
    }

    return null;
  }
}
