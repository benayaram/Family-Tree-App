import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  bool _isAuthenticated = false;
  bool _isLoading = false;
  Map<String, dynamic>? _user;
  String? _errorMessage;

  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  Map<String, dynamic>? get user => _user;
  String? get errorMessage => _errorMessage;

  Future<bool> checkAuth() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await ApiService.init();
      if (ApiService.token != null) {
        final userData = await ApiService.getMe();
        _user = userData;
        _isAuthenticated = true;
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      // Token invalid or network error
      await ApiService.setToken(null);
      _user = null;
      _isAuthenticated = false;
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> register(
    String name,
    String email,
    String password, {
    String? familyId,
    String? profileId,
    String? inviteCode,
    String? passcode,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await ApiService.register(
        name,
        email,
        password,
        familyId: familyId,
        profileId: profileId,
        inviteCode: inviteCode,
        passcode: passcode,
      );
      _user = data['user'];
      _isAuthenticated = true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isAuthenticated = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final data = await ApiService.login(email, password);
      _user = data['user'];
      _isAuthenticated = true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _isAuthenticated = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await ApiService.setToken(null);
    _user = null;
    _isAuthenticated = false;
    notifyListeners();
  }

  Future<void> toggleAdmin() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await ApiService.toggleAdmin();
      if (_user != null) {
        _user = Map<String, dynamic>.from(_user!)..['role'] = res['role'];
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearErrors() {
    _errorMessage = null;
    notifyListeners();
  }
}
