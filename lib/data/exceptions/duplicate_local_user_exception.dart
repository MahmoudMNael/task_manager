class DuplicateLocalUserException implements Exception {
  DuplicateLocalUserException(this.message);

  final String message;

  @override
  String toString() => message;
}
