class SyncOperation {
  const SyncOperation({
    this.id,
    required this.userId,
    required this.operationType,
    required this.entityType,
    required this.entityKey,
    required this.payloadJson,
    this.status = 'pending',
    this.createdAt,
  });

  final int? id;
  final String userId;
  final String operationType;
  final String entityType;
  final String entityKey;
  final String payloadJson;
  final String status;
  final DateTime? createdAt;

  SyncOperation copyWith({
    int? id,
    String? userId,
    String? operationType,
    String? entityType,
    String? entityKey,
    String? payloadJson,
    String? status,
    DateTime? createdAt,
  }) {
    return SyncOperation(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      operationType: operationType ?? this.operationType,
      entityType: entityType ?? this.entityType,
      entityKey: entityKey ?? this.entityKey,
      payloadJson: payloadJson ?? this.payloadJson,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory SyncOperation.fromMap(Map<String, Object?> map) {
    return SyncOperation(
      id: map['id'] as int?,
      userId: (map['user_id'] as String?) ?? '',
      operationType: map['operation_type'] as String,
      entityType: map['entity_type'] as String,
      entityKey: map['entity_key'] as String,
      payloadJson: map['payload_json'] as String,
      status: (map['status'] as String?) ?? 'pending',
      createdAt: _fromEpoch(map['created_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'operation_type': operationType,
      'entity_type': entityType,
      'entity_key': entityKey,
      'payload_json': payloadJson,
      'status': status,
      'created_at': createdAt?.millisecondsSinceEpoch,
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
