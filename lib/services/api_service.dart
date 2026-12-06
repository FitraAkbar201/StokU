import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/supabase_config.dart';
import '../exceptions/app_exception.dart';

class ApiService {
  static const Duration _timeout = Duration(seconds: 20);

  Uri _barangUri() {
    try {
      SupabaseConfig.validate();

      return Uri.parse('${SupabaseConfig.projectUrl}/rest/v1/barang');
    } catch (e) {
      throw AppException(
        type: AppErrorType.configuration,
        message: 'Konfigurasi Supabase tidak valid: $e',
      );
    }
  }

  Map<String, String> _headers(String accessToken) {
    return {
      'apikey': SupabaseConfig.publishableKey,
      'Authorization': 'Bearer $accessToken',
      'Content-Type': 'application/json',
      'Prefer': 'return=representation',
    };
  }

  AppException _buatError(http.Response response, String operasi) {
    final statusCode = response.statusCode;
    String pesan = response.body;

    try {
      final data = jsonDecode(response.body);

      if (data is Map<String, dynamic>) {
        pesan =
            data['message']?.toString() ??
            data['msg']?.toString() ??
            data['error_description']?.toString() ??
            data['error']?.toString() ??
            response.body;
      }
    } catch (_) {
      // Gunakan response body jika bukan JSON.
    }

    AppErrorType type;

    if (statusCode == 401) {
      type = AppErrorType.authentication;
    } else if (statusCode == 403) {
      type = AppErrorType.authorization;
    } else if (statusCode == 400 || statusCode == 404 || statusCode == 409) {
      type = AppErrorType.validation;
    } else if (statusCode >= 500) {
      type = AppErrorType.server;
    } else {
      type = AppErrorType.unknown;
    }

    return AppException(
      type: type,
      statusCode: statusCode,
      message: '$operasi gagal ($statusCode): $pesan',
    );
  }

  Future<T> _jalankanRequest<T>(Future<T> Function() request) async {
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
        message: 'Terjadi kesalahan saat mengakses server: $e',
      );
    }
  }

  Future<List<dynamic>> ambilBarang(String accessToken) async {
    return _jalankanRequest(() async {
      final response = await http.get(
        _barangUri().replace(
          queryParameters: {'select': '*', 'order': 'created_at.desc'},
        ),
        headers: _headers(accessToken),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as List<dynamic>;
      }

      throw _buatError(response, 'Gagal mengambil barang');
    });
  }

  Future<Map<String, dynamic>> tambahBarang({
    required String accessToken,
    required Map<String, dynamic> data,
  }) async {
    return _jalankanRequest(() async {
      final response = await http.post(
        _barangUri(),
        headers: _headers(accessToken),
        body: jsonEncode(data),
      );

      if (response.statusCode == 201) {
        return (jsonDecode(response.body) as List).first
            as Map<String, dynamic>;
      }

      throw _buatError(response, 'Gagal menambahkan barang');
    });
  }

  Future<Map<String, dynamic>> editBarang({
    required String accessToken,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    return _jalankanRequest(() async {
      final response = await http.patch(
        _barangUri().replace(queryParameters: {'id': 'eq.$id'}),
        headers: _headers(accessToken),
        body: jsonEncode(data),
      );

      if (response.statusCode == 200) {
        final hasil = jsonDecode(response.body) as List;

        if (hasil.isNotEmpty) {
          return hasil.first as Map<String, dynamic>;
        }

        throw const AppException(
          type: AppErrorType.validation,
          message: 'Data barang tidak ditemukan.',
        );
      }

      throw _buatError(response, 'Gagal memperbarui barang');
    });
  }

  Future<void> hapusBarang({
    required String accessToken,
    required String id,
  }) async {
    await _jalankanRequest(() async {
      final response = await http.delete(
        _barangUri().replace(queryParameters: {'id': 'eq.$id'}),
        headers: _headers(accessToken),
      );

      if (response.statusCode != 204 && response.statusCode != 200) {
        throw _buatError(response, 'Gagal menghapus barang');
      }
    });
  }
}
