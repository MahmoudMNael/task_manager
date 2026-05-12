import 'package:shared_preferences/shared_preferences.dart';

class SessionSnapshot {
  const SessionSnapshot({
    required this.email,
    required this.jwt,
    required this.isAuthenticated,
    required this.userId,
  });

  final String email;
  final String jwt;
  final bool isAuthenticated;
  final String userId;
}

class SessionStorageService {
  SessionStorageService._();

  static final SessionStorageService instance = SessionStorageService._();

  static const String _emailKey = 'session.email';
  static const String _jwtKey = 'session.jwt';
  static const String _isAuthenticatedKey = 'session.is_authenticated';
  static const String _userIdKey = 'session.user_id';

  Future<SharedPreferences> get _prefs async => SharedPreferences.getInstance();

  Future<void> saveSession({
    required String email,
    required String jwt,
    required bool isAuthenticated,
    required String userId,
  }) async {
    final prefs = await _prefs;
    await prefs.setString(_emailKey, email);
    await prefs.setString(_jwtKey, jwt);
    await prefs.setBool(_isAuthenticatedKey, isAuthenticated);
    await prefs.setString(_userIdKey, userId);
  }

  Future<SessionSnapshot?> readSession() async {
    final prefs = await _prefs;
    final email = prefs.getString(_emailKey);
    if (email == null || email.isEmpty) {
      return null;
    }

    final jwt = prefs.getString(_jwtKey) ?? '';

    return SessionSnapshot(
      email: email,
      jwt: jwt,
      isAuthenticated: prefs.getBool(_isAuthenticatedKey) ?? false,
      userId: prefs.getString(_userIdKey) ?? '',
    );
  }

  Future<void> clearSession() async {
    final prefs = await _prefs;
    await prefs.remove(_emailKey);
    await prefs.remove(_jwtKey);
    await prefs.remove(_isAuthenticatedKey);
    await prefs.remove(_userIdKey);
  }
}
