import 'package:task_manager/data/models/sync_operation.dart';

abstract class SyncOperationHandler {
  String get operationType;

  Future<void> execute(SyncOperation operation);
}
