import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Refresh token lives in the OS keystore (Android Keystore).
/// The access token is kept in memory only (see ApiClient).
class TokenStorage {
  static const _refreshKey = 'refresh_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<String?> readRefresh() async {
    try {
      return await _storage.read(key: _refreshKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveRefresh(String token) async {
    try {
      await _storage.write(key: _refreshKey, value: token);
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _refreshKey);
    } catch (_) {}
  }
}