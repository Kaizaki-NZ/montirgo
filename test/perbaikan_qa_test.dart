// Temuan QA 24 Desember 2026: persetujuan harga, hapus akun, lupa kata sandi,
// dan kemudahan akses (huruf besar, kontras, ukuran tombol, label).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/estimasi.dart';
import 'package:montirgo/core/theme.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/providers/mitra_provider.dart';
import 'package:montirgo/providers/onboarding_provider.dart';
import 'package:montirgo/screens/onboarding/onboarding_screen.dart';
import 'package:montirgo/screens/shared/hapus_akun_screen.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'auth_gate_test.dart' show jalankan;
import 'eskalasi_derek_test.dart' show buatMitra, dikerjakan;
import 'fakes.dart';
import 'm6_servis_test.dart' show Uji, bukaAplikasi, tekan;

/// Huruf asli, supaya ukuran dan warna teks terukur seperti di HP.
Future<void> muatHuruf() async {
  final flutter = Platform.environment['FLUTTER_ROOT'];
  final folder = Directory('$flutter/bin/cache/artifacts/material_fonts');
  final roboto = [
    for (final f in folder.listSync().whereType<File>())
      if (f.uri.pathSegments.last.toLowerCase().startsWith('roboto-')) f,
  ];
  for (final keluarga in ['Roboto', 'PlusJakartaSans']) {
    final pemuat = FontLoader(keluarga);
    for (final f in roboto) {
      pemuat.addFont(f.readAsBytes().then(ByteData.sublistView));
    }
    await pemuat.load();
  }
}

/// Server yang baru membuka order di sekitar setelah tahu posisi mitra.
class _PesananRadius extends FakeOrderService {
  _PesananRadius(this.mitra);

  final FakeMitraService mitra;

  @override
  Future<List<Order>> orderTerbuka() async =>
      mitra.presence.isEmpty ? const [] : super.orderTerbuka();
}

Future<void> periksaAkses(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
}

void main() {
  group('Persetujuan harga', () {
    test('batas sama dengan rumus database', () {
      expect(batasHargaFinal(31000), 81000); // + 50.000
      expect(batasHargaFinal(100000), 150000);
      expect(batasHargaFinal(196501), 294752); // 1,5 × dibulatkan ke atas
    });

    test('ajukan, ditolak, ajukan lagi, disetujui, lalu selesai', () async {
      final pesanan = FakeOrderService();
      final notifikasi = FakeNotificationService();
      final o = dikerjakan(pesanan);
      final om = buatMitra(pesanan, o, notifikasi);
      addTearDown(om.dispose);
      Future<bool> selesai(int harga) =>
          om.selesai(foto: Uint8List(1), hargaFinal: harga);

      expect(om.order.batasHarga, 81000);
      expect(await selesai(90000), isFalse);
      expect(om.galat, contains('Minta persetujuan pelanggan'));

      expect(await om.ajukanHarga(harga: 200000, alasan: 'Ganti aki'), isTrue);
      expect(om.labelTombol, isNull);
      expect(om.bisaSarankanDerek, isFalse);

      await pesanan.jawabHarga(o.id, setuju: false);
      await pumpEventQueue();
      expect(notifikasi.tampil.last, contains('menolak harganya'));
      expect(om.order.batasHarga, 81000);
      expect(om.langkahBerikutnya, contains('Rp81.000'));

      await om.ajukanHarga(harga: 150000, alasan: 'Aki merek lain');
      await pesanan.jawabHarga(o.id, setuju: true);
      await pumpEventQueue();
      expect(notifikasi.tampil.last, contains('setuju harganya'));
      expect(om.order.batasHarga, 150000);
      expect(await selesai(150000), isTrue);
      expect(om.order.finalPrice, 150000);
    });

    test('menarik ajuan tidak memunculkan notifikasi jawaban', () async {
      final pesanan = FakeOrderService()..sebagaiMitra = true;
      final notifikasi = FakeNotificationService();
      final om = buatMitra(pesanan, dikerjakan(pesanan), notifikasi);
      addTearDown(om.dispose);
      await om.ajukanHarga(harga: 200000, alasan: 'Ganti aki');
      expect(await om.tarikHarga(), isTrue);
      await pumpEventQueue();
      expect(om.order.ajuanHarga, isNull);
      expect(om.labelTombol, 'Selesai');
      expect(notifikasi.tampil, isEmpty);
    });

    test('jawaban lewat pemuatan berkala juga diterima', () async {
      final pesanan = FakeOrderService();
      final o = dikerjakan(pesanan);
      final om = buatMitra(pesanan, o);
      addTearDown(om.dispose);
      await om.ajukanHarga(harga: 200000, alasan: 'Ganti aki');
      final lain = FakeOrderService()..pesanan[o.id] = om.order;
      om.sinkron(await lain.jawabHarga(o.id, setuju: true));
      expect(om.order.menungguJawabanHarga, isFalse);
      expect(om.order.batasHarga, 200000);
    });

    testWidgets('form mitra meminta alasan bila di atas batas', (tester) async {
      final uji = Uji();
      final o = dikerjakan(uji.pesanan);
      await bukaAplikasi(tester, uji, budiOnline);
      await tekan(tester, 'Buka Order Aktif');
      await tekan(tester, 'Selesai');
      final harga = find.widgetWithText(TextField, 'Harga final (Rp)');
      await tester.enterText(harga, '81000');
      await tester.pumpAndSettle();
      expect(find.text('Minta Persetujuan'), findsNothing);
      await tester.enterText(harga, '200000');
      await tester.pumpAndSettle();
      final tombol = find.widgetWithText(FilledButton, 'Minta Persetujuan');
      expect(tester.widget<FilledButton>(tombol).onPressed, isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Alasan harga naik'),
        'Aki harus diganti',
      );
      await tester.pumpAndSettle();
      await tekan(tester, 'Minta Persetujuan');
      expect(find.text('Menunggu persetujuan pelanggan'), findsOneWidget);
      expect(find.text('Tarik Ajuan Harga'), findsOneWidget);

      await uji.pesanan.jawabHarga(o.id, setuju: true);
      await tester.pumpAndSettle();
      await tekan(tester, 'Selesai');
      expect(find.widgetWithText(TextField, '200000'), findsOneWidget);
      expect(find.text('Minta Persetujuan'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    for (final setuju in [true, false]) {
      testWidgets('pelanggan ${setuju ? 'menyetujui' : 'menolak'}', (
        tester,
      ) async {
        final uji = Uji();
        final o = dikerjakan(uji.pesanan);
        await bukaAplikasi(tester, uji, rina, ukuran: const Size(360, 640));
        await uji.pesanan.ajukanHarga(
          o.id,
          harga: 200000,
          alasan: 'Aki harus diganti',
        );
        await tester.pumpAndSettle();
        expect(uji.notifikasi.tampil.single, contains('harga baru'));
        await tekan(tester, 'Lihat');
        expect(find.text('Setujui harga baru?'), findsOneWidget);
        expect(find.text('Alasan: Aki harus diganti'), findsOneWidget);
        await tekan(tester, setuju ? 'Setuju Rp200.000' : 'Tolak Harga Baru');
        final a = uji.pesanan.pesanan[o.id]!.ajuanHarga!;
        expect(
          a.jawaban,
          setuju ? JawabanHarga.disetujui : JawabanHarga.ditolak,
        );
        expect(find.text('Setujui harga baru?'), findsNothing);
        expect(uji.notifikasi.tampil, hasLength(1));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  test(
    'order di sekitar dimuat lagi setelah posisi pertama terkirim',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final mitra = FakeMitraService();
      final pesanan = _PesananRadius(mitra)..tambahOrderTerbuka();
      final provider = MitraProvider(
        pesanan: pesanan,
        mitra: mitra,
        lokasi: FakeLocationService(
          IzinLokasi.diizinkan,
          posisi: const LatLng(-7.7956, 110.3695),
        ),
        notifikasi: FakeNotificationService(),
        profil: budi,
      );
      addTearDown(provider.dispose);
      await provider.mulai();
      await provider.aturOnline(true);
      await pumpEventQueue();
      expect(provider.orderMasuk, hasLength(1));
    },
  );

  test('nama lawan order tetap ada setelah profilnya tertutup', () {
    final r = RelasiOrder.fromMap(const {
      'pelanggan': null,
      'mitra': null,
      'customer_name': 'Rina',
      'partner_name': 'Budi',
    });
    expect((r.namaPelanggan, r.namaMitra, r.hpMitra), ('Rina', 'Budi', null));
  });

  group('Akun', () {
    Future<void> bukaHapus(WidgetTester tester) async {
      await tester.tap(find.text('Akun').last);
      await tester.pumpAndSettle();
      await tekan(tester, 'Pengaturan');
      await tekan(tester, 'Hapus Akun');
      expect(find.byType(HapusAkunScreen), findsOneWidget);
    }

    testWidgets('hapus akun: ketik HAPUS, lalu kembali ke Masuk', (
      tester,
    ) async {
      final (auth, _) = await jalankan(tester, userIdAwal: rina.id);
      await bukaHapus(tester);
      final tombol = find.widgetWithText(FilledButton, 'Hapus Akun Selamanya');
      expect(tester.widget<FilledButton>(tombol).onPressed, isNull);

      auth.halanganHapus = 'Masih ada pesanan berjalan.';
      await tester.enterText(find.byType(TextField), 'hapus');
      await tester.pumpAndSettle();
      await tester.tap(tombol);
      await tester.pumpAndSettle();
      expect(find.text('Masih ada pesanan berjalan.'), findsOneWidget);
      expect(auth.akunDihapus, isFalse);

      auth.halanganHapus = null;
      await tester.tap(tombol);
      await tester.pumpAndSettle();
      expect(auth.akunDihapus, isTrue);
      expect(find.text('Buat Akun Baru'), findsOneWidget);
      expect(find.textContaining('sudah dihapus'), findsOneWidget);
    });

    testWidgets('mitra yang belum terverifikasi bisa membuka Hapus Akun', (
      tester,
    ) async {
      await jalankan(tester, userIdAwal: dedi.id);
      await tester.tap(find.byTooltip('Pengaturan'));
      await tester.pumpAndSettle();
      await tekan(tester, 'Hapus Akun');
      expect(find.textContaining('Dokumen pendaftaran'), findsOneWidget);
    });

    testWidgets('lupa sandi: kirim tautan, buka, ganti, masuk Beranda', (
      tester,
    ) async {
      final (auth, _) = await jalankan(tester);
      await tekan(tester, 'Lupa kata sandi?');
      await tekan(tester, 'Kirim Tautan');
      expect(auth.tautanSandi, isEmpty); // email belum diisi
      await tester.enterText(find.byType(TextFormField), 'rina@montirgo.test');
      await tekan(tester, 'Kirim Tautan');
      expect(auth.tautanSandi, ['rina@montirgo.test']);
      expect(find.textContaining('sudah dikirim'), findsOneWidget);

      auth.bukaTautanSandi(rina.id);
      await tester.pumpAndSettle();
      expect(find.text('Kata Sandi Baru'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'pendek');
      await tekan(tester, 'Simpan Kata Sandi');
      expect(auth.sandiBaru, isNull);
      await tester.enterText(find.byType(TextFormField), 'sandi-baru-1');
      await tekan(tester, 'Simpan Kata Sandi');
      expect(auth.sandiBaru, 'sandi-baru-1');
      expect(find.text('Halo, Rina'), findsOneWidget);
    });

    testWidgets('tautan kedaluwarsa dijelaskan di layar Masuk', (tester) async {
      final (auth, _) = await jalankan(tester);
      auth.tautanGagal(const SocketException('offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tautan dari email'), findsNothing);
      auth.tautanGagal(
        const AuthException(
          'Email link is invalid or has expired',
          statusCode: 'otp_expired',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Tautan dari email'), findsOneWidget);
    });

    testWidgets('Kebijakan Privasi terbaca dari layar Daftar', (tester) async {
      await jalankan(tester);
      await tekan(tester, 'Buat Akun Baru');
      final tautan = find.text('Baca Kebijakan Privasi');
      await tester.scrollUntilVisible(
        tautan,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(tautan);
      await tester.pumpAndSettle();
      expect(find.text('Data yang kami kumpulkan'), findsOneWidget);
    });
  });

  group('Kemudahan akses', () {
    setUpAll(muatHuruf);

    for (final (nama, ukuran, skala) in [
      ('huruf 200%', const Size(360, 640), 2.0),
      ('mendatar', const Size(740, 360), 1.0),
    ]) {
      testWidgets('onboarding tidak terpotong: $nama', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = ukuran;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => OnboardingProvider(prefs),
            child: MaterialApp(
              theme: lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(skala)),
                child: child!,
              ),
              home: const OnboardingScreen(),
            ),
          ),
        );
        for (var i = 0; i < 3; i++) {
          expect(tester.takeException(), isNull);
          if (i < 2) await tester.tap(find.text('Lanjut'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Mulai Sekarang'), findsOneWidget);
      });
    }

    testWidgets('Beranda, Pesanan, Darurat, dan Derek', (tester) async {
      final semantik = tester.ensureSemantics();
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina, ukuran: const Size(411, 914));
      expect(find.bySemanticsLabel('Peta lokasimu'), findsOneWidget);
      await periksaAkses(tester);

      await tester.tap(find.text('Pesanan').last);
      await tester.pumpAndSettle();
      await periksaAkses(tester);

      await tester.tap(find.text('Beranda').last);
      await tester.pumpAndSettle();
      await tekan(tester, 'Darurat');
      await periksaAkses(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tekan(tester, 'Derek');
      await periksaAkses(tester);
      semantik.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('layar akun baru', (tester) async {
      final semantik = tester.ensureSemantics();
      await jalankan(tester);
      await periksaAkses(tester);
      await tekan(tester, 'Lupa kata sandi?');
      await tekan(tester, 'Kirim Tautan'); // pesan validasi ikut diperiksa
      await periksaAkses(tester);
      semantik.dispose();
    });

    testWidgets('Hapus Akun dan ajuan harga di HP kecil, huruf 1,5×', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantik = tester.ensureSemantics();
      final uji = Uji();
      final o = dikerjakan(uji.pesanan);
      await uji.pesanan.ajukanHarga(o.id, harga: 200000, alasan: 'Ganti aki');
      await bukaAplikasi(tester, uji, rina, ukuran: const Size(320, 640));
      await tekan(tester, 'Lihat');
      expect(find.text('Setujui harga baru?'), findsOneWidget);
      await periksaAkses(tester);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Akun').last);
      await tester.pumpAndSettle();
      await tekan(tester, 'Pengaturan');
      await tekan(tester, 'Hapus Akun');
      expect(tester.takeException(), isNull);
      await periksaAkses(tester);
      semantik.dispose();
      await tester.pumpWidget(const SizedBox());
    });
  });
}
