import 'package:flutter_test/flutter_test.dart';
import 'package:stoku/exceptions/app_exception.dart';
import 'package:stoku/providers/auth_provider.dart';
import 'package:stoku/services/auth_service.dart';

// Simulasi AuthService yang mengembalikan user lokal,
// tetapi server menolak sesi autentikasinya.
class FakeInvalidAuthService extends AuthService {
  @override
  Future<String?> ambilUserIdLokal() async {
    return '00000000-0000-0000-0000-000000000001';
  }

  @override
  Future<Map<String, dynamic>?> verifikasiSesi() async {
    throw const AppException(
      type: AppErrorType.authentication,
      message: 'Sesi tidak valid. Silakan login kembali.',
    );
  }
}

void main() {
  test('AuthProvider menolak sesi ketika token tidak valid', () async {
    final authProvider = AuthProvider(authService: FakeInvalidAuthService());

    await authProvider.cekSesi();

    expect(authProvider.isAuthenticated, false);
    expect(
      authProvider.errorMessage,
      'Sesi tidak valid. Silakan login kembali.',
    );

    authProvider.dispose();
  });
}
