import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/user_profile.dart';

enum AuthStatus { checking, signedOut, signedIn }

class AuthController extends ChangeNotifier {
  AuthController(this.api);

  final ApiClient api;

  AuthStatus status = AuthStatus.checking;
  UserProfile? user;

  /// Shown on the login screen (e.g. "session expired").
  String? notice;

  /// Called once at app start: silent sign-in if a refresh token is saved.
  Future<void> restore() async {
    try {
      final profile = await api.resume();
      if (profile != null && profile.role == 'STUDENT') {
        user = profile;
        status = AuthStatus.signedIn;
      } else {
        if (profile != null) await api.logout();
        status = AuthStatus.signedOut;
      }
    } on ApiException {
      status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final profile = await api.login(email, password);
    if (profile.role != 'STUDENT') {
      await api.logout();
      throw const ApiException('This app is for student accounts only.', 403);
    }
    user = profile;
    notice = null;
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> logout() async {
    final pending = api.logout(); // clears local tokens immediately
    user = null;
    notice = null;
    status = AuthStatus.signedOut;
    notifyListeners();
    await pending;
  }

  /// Token could not be refreshed: send the student back to login.
  void expireSession() {
    if (status != AuthStatus.signedIn) return;
    user = null;
    notice = 'Your session has expired. Please sign in again.';
    status = AuthStatus.signedOut;
    notifyListeners();
  }
}