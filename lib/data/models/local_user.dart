class LocalUser {
  const LocalUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.studentId,
    this.gender,
    this.academicLevel,
    this.profileImagePath,
    required this.passwordHash,
    this.syncStatus = 'pending',
    this.createdAt,
    this.updatedAt,
    this.lastSyncedAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String studentId;
  final String? gender;
  final int? academicLevel;
  final String? profileImagePath;
  final String passwordHash;
  final String syncStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastSyncedAt;

  LocalUser copyWith({
    String? id,
    String? fullName,
    String? email,
    String? studentId,
    String? gender,
    int? academicLevel,
    String? profileImagePath,
    String? passwordHash,
    String? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastSyncedAt,
  }) {
    return LocalUser(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      studentId: studentId ?? this.studentId,
      gender: gender ?? this.gender,
      academicLevel: academicLevel ?? this.academicLevel,
      profileImagePath: profileImagePath ?? this.profileImagePath,
      passwordHash: passwordHash ?? this.passwordHash,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  factory LocalUser.fromMap(Map<String, Object?> map) {
    return LocalUser(
      id: map['id'] as String,
      fullName: map['full_name'] as String,
      email: map['email'] as String,
      studentId: map['student_id'] as String,
      gender: map['gender'] as String?,
      academicLevel: map['academic_level'] as int?,
      profileImagePath: map['profile_image_path'] as String?,
      passwordHash: map['password_hash'] as String,
      syncStatus: (map['sync_status'] as String?) ?? 'pending',
      createdAt: _fromEpoch(map['created_at']),
      updatedAt: _fromEpoch(map['updated_at']),
      lastSyncedAt: _fromEpoch(map['last_synced_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'student_id': studentId,
      'gender': gender,
      'academic_level': academicLevel,
      'profile_image_path': profileImagePath,
      'password_hash': passwordHash,
      'sync_status': syncStatus,
      'created_at': createdAt?.millisecondsSinceEpoch,
      'updated_at': updatedAt?.millisecondsSinceEpoch,
      'last_synced_at': lastSyncedAt?.millisecondsSinceEpoch,
    };
  }

  static DateTime? _fromEpoch(Object? value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) {
        return DateTime.fromMillisecondsSinceEpoch(parsed);
      }
    }

    return null;
  }
}
