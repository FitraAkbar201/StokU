import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../config/supabase_config.dart';
import '../exceptions/app_exception.dart';

class AuthService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';

  static const Duration _timeout = Duration(seconds: 20);

  Map<String, String> _headers() {
    try {
      SupabaseConfig.validate();

      return {
        'apikey': SupabaseConfig.publishableKey,
        'Content-Type': 'application/json',
      };
    } catch (e) {
      throw AppException(
        type: AppErrorType.configuration,
        message: 'Konfigurasi Supabase tidak valid: $e',
      );
    }
  }

  Uri _authUri(String endpoint) {
    return Uri.parse('${SupabaseConfig.projectUrl}/auth/v1/$endpoint');
  }

  String _pesanError(http.Response response) {
    try {
      final data = jsonDecode(response.body);

      if (data is Map<String, dynamic>) {
        return data['msg']?.toString() ??
            data['message']?.toString() ??
            data['error_description']?.toString() ??
            data['error']?.toString() ??
            response.body;
      }
    } catch (_) {
      return response.body;
    }

    return response.body;
  }

  AppException _buatError(http.Response response, String operasi) {
    final statusCode = response.statusCode;

    AppErrorType type;

    if (statusCode == 401) {
      type = AppErrorType.authentication;
    } else if (statusCode == 403) {
      type = AppErrorType.authorization;
    } else if (statusCode == 400 || statusCode == 422) {
      type = AppErrorType.validation;
    } else if (statusCode >= 500) {
      type = AppErrorType.server;
    } else {
      type = AppErrorType.unknown;
    }

    return AppException(
      type: type,
      statusCode: statusCode,
      message: '$operasi gagal: ${_pesanError(response)}',
    );
  }

  Future<http.Response> _request(
    Future<http.Response> Function() request,
  ) async {
    try {
      return await request().timeout(_timeout);
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const AppException(
        type: AppErrorType.network,
        message: 'Permintaan ke server melewati batas waktu.',
      );
    } on http.ClientException {
      throw const AppException(
        type: AppErrorType.network,
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    } catch (e) {
      throw AppException(
        type: AppErrorType.unknown,
        message: 'Terjadi kesalahan autentikasi: $e',
      );
    }
  }

  Future<void> _simpanToken(Map<String, dynamic> data) async {
    final accessToken = data['access_token'];
    final refreshToken = data['refresh_token'];

    if (accessToken != null) {
      await _storage.write(key: _accessTokenKey, value: accessToken.toString());
    }

    if (refreshToken != null) {
      await _storage.write(
        key: _refreshTokenKey,
        value: refreshToken.toString(),
      );
    }
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      () => http.post(
        _authUri('signup'),
        headers: _headers(),
        body: jsonEncode({'email': email, 'password': password}),
      ),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw _buatError(response, 'Registrasi');
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      () => http.post(
        _authUri('token?grant_type=password'),
        headers: _headers(),
        body: jsonEncode({'email': email, 'password': password}),
      ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;

      await _simpanToken(data);

      return data;
    }

    throw _buatError(response, 'Login');
  }

  Future<void> logout() async {
    final accessToken = await ambilAccessToken();

    try {
      if (accessToken != null) {
        final response = await _request(
          () => http.post(
            _authUri('logout'),
            headers: {..._headers(), 'Authorization': 'Bearer $accessToken'},
          ),
        );

        if (response.statusCode != 200 && response.statusCode != 204) {
          throw _buatError(response, 'Logout');
        }
      }
    } finally {
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);
    }
  }

  Future<Map<String, dynamic>> refreshToken() async {
    final refreshToken = await ambilRefreshToken();

    if (refreshToken == null || refreshToken.isEmpty) {
      throw const AppException(
        type: AppErrorType.authentication,
        message: 'Refresh token tidak ditemukan. Silakan login kembali.',
      );
    }

    final response = await _request(
      () => http.post(
        _authUri('token?grant_type=refresh_token'),
        headers: _headers(),
        body: jsonEncode({'refresh_token': refreshToken}),
      ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;

      await _simpanToken(data);

      return data;
    }

    if (response.statusCode == 400 || response.statusCode == 401) {
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);

      throw AppException(
        type: AppErrorType.authentication,
        statusCode: response.statusCode,
        message:
            'Sesi login telah berakhir. Silakan login kembali. '
            '${_pesanError(response)}',
      );
    }

    throw _buatError(response, 'Refresh token');
  }

  Future<Map<String, dynamic>?> verifikasiSesi() async {
    var token = await ambilAccessToken();

    if (token == null || token.isEmpty) {
      return null;
    }

    Future<http.Response> periksaPengguna(String accessToken) {
      return _request(
        () => http.get(
          _authUri('user'),
          headers: {..._headers(), 'Authorization': 'Bearer $accessToken'},
        ),
      );
    }

    var response = await periksaPengguna(token);

    if (response.statusCode == 401) {
      final data = await refreshToken();
      final refreshedToken = data['access_token']?.toString();

      if (refreshedToken == null || refreshedToken.isEmpty) {
        throw const AppException(
          type: AppErrorType.authentication,
          message: 'Access token baru tidak tersedia. Silakan login kembali.',
        );
      }

      token = refreshedToken;
      response = await periksaPengguna(token);
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    if (response.statusCode == 401) {
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);

      throw const AppException(
        type: AppErrorType.authentication,
        message: 'Sesi login tidak valid. Silakan login kembali.',
      );
    }

    throw _buatError(response, 'Verifikasi sesi');
  }

  Future<String?> ambilUserIdLokal() async {
    try {
      final token = await ambilAccessToken();

      if (token == null || token.isEmpty) {
        return null;
      }

      final bagianToken = token.split('.');

      if (bagianToken.length != 3) {
        return null;
      }

      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(bagianToken[1]))),
      );

      if (payload is Map<String, dynamic>) {
        final userId = payload['sub']?.toString();

        if (userId != null && userId.isNotEmpty) {
          return userId;
        }
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> ambilAccessToken() async {
    return _storage.read(key: _accessTokenKey);
  }

  Future<String?> ambilRefreshToken() async {
    return _storage.read(key: _refreshTokenKey);
  }
}
