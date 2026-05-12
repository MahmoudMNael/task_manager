class InvalidCredentialsException implements Exception {
  InvalidCredentialsException(this.message);

  final String message;

  @override
  String toString() => message;
}
