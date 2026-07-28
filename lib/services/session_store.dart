import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class UserSession {
  const UserSession({
    required this.userId,
    required this.username,
    required this.accessToken,
    required this.refreshToken,
  });

  final String userId;
  final String username;
  final String accessToken;
  final String refreshToken;

  UserSession copyWith({
    String? accessToken,
    String? refreshToken,
    String? username,
  }) {
    return UserSession(
      userId: userId,
      username: username ?? this.username,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
    );
  }
}

class SessionStore {
  SessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _userIdKey = 'session_user_id';
  static const _usernameKey = 'session_username';
  static const _accessTokenKey = 'session_access_token';
  static const _refreshTokenKey = 'session_refresh_token';

  final FlutterSecureStorage _storage;
  UserSession? _memorySession;

  Future<UserSession?> read() async {
    if (_memorySession != null) return _memorySession;
    final values = await _storage.readAll();
    final userId = values[_userIdKey];
    final username = values[_usernameKey];
    final accessToken = values[_accessTokenKey];
    final refreshToken = values[_refreshTokenKey];
    if (userId == null ||
        username == null ||
        accessToken == null ||
        refreshToken == null) {
      return null;
    }
    return _memorySession = UserSession(
      userId: userId,
      username: username,
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  Future<void> write(UserSession session) async {
    _memorySession = session;
    await Future.wait([
      _storage.write(key: _userIdKey, value: session.userId),
      _storage.write(key: _usernameKey, value: session.username),
      _storage.write(key: _accessTokenKey, value: session.accessToken),
      _storage.write(key: _refreshTokenKey, value: session.refreshToken),
    ]);
  }

  Future<void> clear() async {
    _memorySession = null;
    await Future.wait([
      _storage.delete(key: _userIdKey),
      _storage.delete(key: _usernameKey),
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
    ]);
  }
}
