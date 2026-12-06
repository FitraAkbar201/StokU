import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stoku/main.dart';
import 'package:stoku/providers/auth_provider.dart';
import 'package:stoku/providers/barang_provider.dart';

// Provider autentikasi khusus untuk pengujian.
class FakeAuthProvider extends AuthProvider {
  @override
  bool get isCheckingSession => false;

  @override
  bool get isAuthenticated => true;

  @override
  Future<void> cekSesi() async {}
}

// Provider barang khusus untuk pengujian.
class FakeBarangProvider extends BarangProvider {
  @override
  Future<bool> muatBarang() async {
    return true;
  }
}

void main() {
  testWidgets('StokU menampilkan Dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(),
          ),
          ChangeNotifierProvider<BarangProvider>(
            create: (_) => FakeBarangProvider(),
          ),
        ],
        child: const StokUApp(),
      ),
    );

    // Jalankan satu frame tambahan tanpa menunggu seluruh animasi selesai.
    await tester.pump();

    expect(find.text('StokU'), findsOneWidget);
    expect(find.text('Selamat datang!'), findsOneWidget);
  });
}
