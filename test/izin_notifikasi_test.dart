// Android 13+: tanpa izin, notifikasi tidak pernah muncul. Izin diminta saat
// ada kabar yang ditunggu, bukan saat aplikasi dibuka.
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/providers/pesanan_aktif_provider.dart';

import 'fakes.dart';
import 'm6_servis_test.dart' show tekan;
import 'mitra_test.dart' show bukaBerandaMitra;

void main() {
  group('Pelanggan', () {
    late FakeOrderService pesanan;
    late FakeNotificationService notifikasi;
    late PesananAktifProvider aktif;

    setUp(() {
      pesanan = FakeOrderService();
      notifikasi = FakeNotificationService();
      aktif = PesananAktifProvider(pesanan, notifikasi)..gantiAkun(rina.id);
      addTearDown(aktif.dispose);
    });

    test('tidak diminta selama belum ada pesanan', () async {
      await aktif.muat();
      expect(notifikasi.kaliMintaIzin, 0);
    });

    test('diminta sekali saat pesanan dibuat', () async {
      aktif.perbarui(pesanan.tambahOrderTerbuka());
      expect(notifikasi.kaliMintaIzin, 1);
      await aktif.muat(); // pesanan yang sama, tidak ditanya lagi
      expect(notifikasi.kaliMintaIzin, 1);
    });

    test('diminta saat masuk dengan pesanan yang masih berjalan', () async {
      pesanan.tambahOrderTerbuka();
      await aktif.muat();
      expect(notifikasi.kaliMintaIzin, 1);
    });
  });

  group('Mitra', () {
    testWidgets('sudah online saat masuk: langsung diminta', (tester) async {
      final uji = await bukaBerandaMitra(tester, online: true);
      expect(uji.notifikasi.kaliMintaIzin, 1);
    });

    testWidgets('offline: baru diminta saat online', (tester) async {
      final uji = await bukaBerandaMitra(tester);
      expect(uji.notifikasi.kaliMintaIzin, 0);
      await tekan(tester, 'Mulai Terima Order');
      expect(uji.notifikasi.kaliMintaIzin, 1);
    });
  });
}
