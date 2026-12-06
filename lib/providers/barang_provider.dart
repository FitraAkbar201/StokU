import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import '../exceptions/app_exception.dart';
import '../models/barang.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';

class BarangProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  final AuthService _authService = AuthService();
  final DatabaseService _databaseService = DatabaseService.instance;
  final SyncService _syncService = SyncService();
  final Connectivity _connectivity = Connectivity();

  StreamSubscription<List<ConnectivityResult>>? _koneksiSubscription;

  final List<Barang> _daftarBarang = [];

  bool _isLoading = false;
  String? _errorMessage;
  bool _isOffline = false;
  bool _autoSyncRunning = false;
  bool _autoSyncRequested = false;

  BarangProvider() {
    _pantauKoneksi();
  }

  List<Barang> get daftarBarang => List.unmodifiable(_daftarBarang);

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get isOffline => _isOffline;

  bool get isSyncing => _syncService.isSyncing;

  int get jumlahBarang => _daftarBarang.length;

  int get jumlahStokMenipis =>
      _daftarBarang.where((barang) => barang.stok <= 5).length;

  void _pantauKoneksi() {
    _koneksiSubscription = _connectivity.onConnectivityChanged.listen(
      _tanganiPerubahanKoneksi,
      onError: (error) {
        debugPrint('Gagal memantau koneksi: $error');
      },
    );
  }

  void _tanganiPerubahanKoneksi(List<ConnectivityResult> hasil) {
    final koneksiTersedia = hasil.any(
      (item) => item != ConnectivityResult.none,
    );

    _isOffline = !koneksiTersedia;
    notifyListeners();

    if (koneksiTersedia) {
      _cobaSinkronisasiOtomatis();
    }
  }

  Future<String> _ambilUserIdLokal() async {
    final userId = await _authService.ambilUserIdLokal();

    if (userId == null || userId.isEmpty) {
      throw const AppException(
        type: AppErrorType.authentication,
        message: 'Identitas pengguna tidak ditemukan. Silakan login kembali.',
      );
    }

    return userId;
  }

  Future<void> _perbaruiDataDariServer(String userId) async {
    final accessToken = await _authService.ambilAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
      throw const AppException(
        type: AppErrorType.authentication,
        message: 'Access token tidak ditemukan. Silakan login kembali.',
      );
    }

    final dataServer = await _apiService.ambilBarang(accessToken);

    final daftarDataServer = dataServer
        .map((item) => item as Map<String, dynamic>)
        .toList();

    await _databaseService.perbaruiCacheDariServer(userId, daftarDataServer);

    await _muatBarangLokal(userId);
  }

  Future<bool> muatBarang() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final userId = await _ambilUserIdLokal();

      await _muatBarangLokal(userId);

      final sinkronBerhasil = await _syncService.sinkronisasi();

      await _perbaruiDataDariServer(userId);

      _isOffline = false;

      if (!sinkronBerhasil) {
        _errorMessage = _syncService.errorMessage;
      } else {
        _errorMessage = null;
      }

      return true;
    } on AppException catch (e) {
      _isOffline = e.type == AppErrorType.network;

      if (_isOffline) {
        _errorMessage = _daftarBarang.isEmpty
            ? 'Tidak dapat terhubung ke Supabase dan belum ada data lokal.'
            : 'Koneksi internet bermasalah. Data lokal tetap dapat digunakan.';
      } else {
        _errorMessage = e.message;
      }

      return _daftarBarang.isNotEmpty;
    } catch (e) {
      _isOffline = false;
      _errorMessage = 'Terjadi kesalahan saat memuat barang: $e';

      return _daftarBarang.isNotEmpty;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> _muatBarangLokal(String userId) async {
    final dataLokal = await _databaseService.ambilBarangLokal(userId);

    _daftarBarang
      ..clear()
      ..addAll(dataLokal.map(Barang.fromLocalJson));

    notifyListeners();
  }

  Future<void> _cobaSinkronisasiOtomatis() async {
    _autoSyncRequested = true;

    if (_autoSyncRunning) return;

    _autoSyncRunning = true;

    try {
      while (_autoSyncRequested) {
        _autoSyncRequested = false;

        final berhasil = await _syncService.sinkronisasi();

        if (berhasil) {
          _isOffline = false;
          _errorMessage = null;
        } else {
          _errorMessage = _syncService.errorMessage;
        }

        notifyListeners();
      }
    } catch (e) {
      _errorMessage = 'Sinkronisasi otomatis gagal: $e';
      notifyListeners();
    } finally {
      _autoSyncRunning = false;
    }
  }

  Future<bool> tambahBarang(Barang barang) async {
    _errorMessage = null;

    try {
      final userId = await _ambilUserIdLokal();

      await _databaseService.tambahBarangLokal(
        barang.toLocalJson(userId: userId),
      );

      _daftarBarang.insert(0, barang);

      notifyListeners();

      unawaited(_cobaSinkronisasiOtomatis());

      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> editBarang(Barang barangDiperbarui) async {
    _errorMessage = null;

    try {
      final userId = await _ambilUserIdLokal();

      await _databaseService.editBarangLokal(
        barangDiperbarui.id,
        barangDiperbarui.toLocalJson(userId: userId),
      );

      final index = _daftarBarang.indexWhere(
        (barang) => barang.id == barangDiperbarui.id,
      );

      if (index != -1) {
        _daftarBarang[index] = barangDiperbarui;
      }

      notifyListeners();

      unawaited(_cobaSinkronisasiOtomatis());

      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> hapusBarang(String id) async {
    _errorMessage = null;

    try {
      await _ambilUserIdLokal();

      await _databaseService.hapusBarangLokal(id);

      _daftarBarang.removeWhere((barang) => barang.id == id);

      notifyListeners();

      unawaited(_cobaSinkronisasiOtomatis());

      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> sinkronkanBarang() async {
    final dataBerhasilDimuat = await muatBarang();

    return dataBerhasilDimuat && !_isOffline && _errorMessage == null;
  }

  Barang? cariBarang(String id) {
    for (final barang in _daftarBarang) {
      if (barang.id == id) {
        return barang;
      }
    }

    return null;
  }

  void resetError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_koneksiSubscription?.cancel() ?? Future<void>.value());
    super.dispose();
  }
}
