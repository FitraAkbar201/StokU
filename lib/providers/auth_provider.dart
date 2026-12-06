import 'package:flutter/foundation.dart';

import '../exceptions/app_exception.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;

  AuthProvider({AuthService? authService})
    : _authService = authService ?? AuthService();
  bool _isLoading = false;
  bool _isAuthenticated = false;
  bool _isCheckingSession = true;

  String? _email;
  String? _errorMessage;
  String? _infoMessage;

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  bool get isCheckingSession => _isCheckingSession;

  String? get email => _email;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;

  // Memeriksa sesi login yang tersimpan.
  Future<void> cekSesi() async {
    _isCheckingSession = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = await _authService.ambilUserIdLokal();

      if (userId == null || userId.isEmpty) {
        _isAuthenticated = false;
        _email = null;
        return;
      }

      try {
        final user = await _authService.verifikasiSesi();

        if (user != null) {
          _isAuthenticated = true;
          _email = user['email']?.toString();
        } else {
          _isAuthenticated = false;
          _email = null;
        }
      } on AppException catch (e) {
        if (e.type == AppErrorType.network || e.type == AppErrorType.server) {
          _isAuthenticated = true;
          debugPrint('Verifikasi sesi ditunda: ${e.message}');
        } else if (e.type == AppErrorType.authentication) {
          _isAuthenticated = false;
          _email = null;
          _errorMessage = e.message;
        } else {
          _isAuthenticated = true;
          _errorMessage = e.message;
        }
      }
    } catch (e) {
      _isAuthenticated = false;
      _email = null;
      _errorMessage = 'Gagal memeriksa sesi: $e';
    } finally {
      _isCheckingSession = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String email,
    required String password,
  }) async {
    _setLoading(true);

    _errorMessage = null;
    _infoMessage = null;

    try {
      await _authService.register(email: email, password: password);

      _isAuthenticated = false;
      _email = null;

      _infoMessage =
          'Registrasi berhasil. Silakan login menggunakan '
          'email dan password yang telah didaftarkan.';

      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);

    _errorMessage = null;
    _infoMessage = null;

    try {
      await _authService.login(email: email, password: password);

      _isAuthenticated = true;
      _email = email;

      return true;
    } catch (e) {
      _isAuthenticated = false;
      _email = null;
      _errorMessage = e.toString();

      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    _setLoading(true);

    try {
      await _authService.logout();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isAuthenticated = false;
      _email = null;
      _setLoading(false);
    }
  }

  void resetMessage() {
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
