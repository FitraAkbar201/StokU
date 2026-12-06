import 'package:flutter/foundation.dart';
import '../exceptions/app_exception.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'database_service.dart';

class SyncService {
  final ApiService _apiService = ApiService();
  final AuthService _authService = AuthService();
  final DatabaseService _databaseService = DatabaseService.instance;

  bool _isSyncing = false;
  String? _errorMessage;

  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;

  Future<Map<String, dynamic>> _siapkanSesi() async {
    try {
      final user = await _authService.verifikasiSesi();

      if (user == null || user['id'] == null) {
        throw const AppException(
          type: AppErrorType.authentication,
          message: 'Sesi login tidak ditemukan. Silakan login kembali.',
        );
      }

      final accessToken = await _authService.ambilAccessToken();

      if (accessToken == null || accessToken.isEmpty) {
        throw const AppException(
          type: AppErrorType.authentication,
          message: 'Access token tidak ditemukan. Silakan login kembali.',
        );
      }

      return {'userId': user['id'].toString(), 'accessToken': accessToken};
    } catch (e) {
      if (e is AppException) rethrow;

      throw AppException(
        type: AppErrorType.unknown,
        message: 'Gagal menyiapkan sesi sinkronisasi: $e',
      );
    }
  }

  Future<void> _jalankanDenganToken(
    Future<void> Function(String accessToken) operasi,
  ) async {
    var accessToken = await _authService.ambilAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
      throw const AppException(
        type: AppErrorType.authentication,
        message: 'Access token tidak tersedia. Silakan login kembali.',
      );
    }

    try {
      await operasi(accessToken);
    } on AppException catch (e) {
      if (e.type != AppErrorType.authentication) {
        rethrow;
      }

     
      final user = await _authService.verifikasiSesi();

      if (user == null) {
        throw const AppException(
          type: AppErrorType.authentication,
          message: 'Sesi login telah berakhir. Silakan login kembali.',
        );
      }

      accessToken = await _authService.ambilAccessToken();

      if (accessToken == null || accessToken.isEmpty) {
        throw const AppException(
          type: AppErrorType.authentication,
          message: 'Sesi login telah berakhir. Silakan login kembali.',
        );
      }

      
      await operasi(accessToken);
    }
  }

  Future<bool> sinkronisasi() async {
    if (_isSyncing) return false;

    _isSyncing = true;
    _errorMessage = null;

    bool semuaBerhasil = true;

    try {
      final sesi = await _siapkanSesi();
      final userId = sesi['userId'] as String;

      final dataBelumSinkron = await _databaseService.ambilDataBelumSinkron();

      for (final data in dataBelumSinkron) {
        
        if (data['user_id'] != userId) continue;

        final id = data['id'].toString();
        final status = data['sync_status'];

        try {
          if (status == 'pending_insert') {
            await _jalankanDenganToken((accessToken) {
              return _apiService.tambahBarang(
                accessToken: accessToken,
                data: {
                  'id': id,
                  'user_id': userId,
                  'nama': data['nama'],
                  'kategori': data['kategori'],
                  'harga': data['harga'],
                  'stok': data['stok'],
                  'deskripsi': data['deskripsi'],
                },
              );
            });

            await _databaseService.tandaiSudahSinkron(id);
          } else if (status == 'pending_update') {
            await _jalankanDenganToken((accessToken) {
              return _apiService.editBarang(
                accessToken: accessToken,
                id: id,
                data: {
                  'nama': data['nama'],
                  'kategori': data['kategori'],
                  'harga': data['harga'],
                  'stok': data['stok'],
                  'deskripsi': data['deskripsi'],
                },
              );
            });

            await _databaseService.tandaiSudahSinkron(id);
          } else if (status == 'pending_delete') {
            await _jalankanDenganToken((accessToken) {
              return _apiService.hapusBarang(accessToken: accessToken, id: id);
            });

            await _databaseService.hapusPermanenLokal(id);
          } else {
            throw AppException(
              type: AppErrorType.unknown,
              message: 'Status sinkronisasi barang $id tidak dikenal: $status',
            );
          }
        } on AppException catch (e) {
          semuaBerhasil = false;
          _errorMessage = e.message;

          debugPrint('Gagal sinkronisasi barang $id: ${e.message}');


          if (e.type == AppErrorType.authentication) {
            break;
          }
        } catch (e) {
          semuaBerhasil = false;
          _errorMessage = 'Gagal menyinkronkan barang: $e';

          debugPrint('Gagal sinkronisasi barang $id: $e');
        }
      }

      return semuaBerhasil;
    } on AppException catch (e) {
      semuaBerhasil = false;
      _errorMessage = e.message;

      debugPrint('Sinkronisasi gagal: ${e.message}');

      return false;
    } catch (e) {
      semuaBerhasil = false;
      _errorMessage = 'Terjadi kesalahan saat sinkronisasi: $e';

      debugPrint('Sinkronisasi gagal: $e');

      return false;
    } finally {
      _isSyncing = false;
    }
  }
}
