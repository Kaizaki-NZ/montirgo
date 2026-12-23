import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Menjalankan aplikasi dengan service palsu. [sudahOnboarding] = slide
/// pengenalan sudah pernah dilihat.
Future<(FakeAuthService, FakeLocationService)> jalankan(
  WidgetTester tester, {
  String? userIdAwal,
  bool sudahOnboarding = true,
  IzinLokasi izin = IzinLokasi.diizinkan,
}) async {
  SharedPreferences.setMockInitialValues({
    'onboarding_sudah_dilihat': sudahOnboarding,
  });
  final prefs = await SharedPreferences.getInstance();

  final authService = FakeAuthService(userIdAwal: userIdAwal);
  authService.akun['rina@montirgo.test'] = ('rahasia123', rina.id);
  authService.akun['budi@montirgo.test'] = ('rahasia123', budi.id);
  final profilService = FakeProfileService()
    ..profil.addAll({
      rina.id: rina,
      budi.id: budi,
      dedi.id: dedi,
      admin.id: admin,
    });
  final lokasi = FakeLocationService(izin);
  PetaOsm.tileAktif = false; // tes tidak mengunduh tile peta

  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(authService, profilService),
      profil: profilService,
      layanan: Layanan(
        katalog: FakeCatalogService(),
        kendaraan: FakeVehicleService(),
        pesanan: FakeOrderService(),
        mitra: FakeMitraService(),
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(profilService)
          ..tambahContoh(dedi),
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: FakeNotificationService(),
      ),
      lokasi: lokasi,
    ),
  );
  await tester.pumpAndSettle();
  return (authService, lokasi);
}

Future<void> isiMasuk(WidgetTester tester, String email, String sandi) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), sandi);
  await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pertama kali dibuka: onboarding, Lewati → Masuk', (
    tester,
  ) async {
    await jalankan(tester, sudahOnboarding: false);
    expect(find.text('Mogok di jalan? Tenang.'), findsOneWidget);

    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(
      find.text('Masuk untuk memanggil montir atau menerima order.'),
      findsOneWidget,
    );
  });

  testWidgets('onboarding: Lanjut sampai slide 3 lalu Mulai Sekarang', (
    tester,
  ) async {
    await jalankan(tester, sudahOnboarding: false);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pantau sampai selesai'), findsOneWidget);

    await tester.tap(find.text('Mulai Sekarang'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Akun Baru'), findsOneWidget);
  });

  testWidgets('Masuk dengan isian kosong menampilkan pesan validasi', (
    tester,
  ) async {
    await jalankan(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Isi email kamu.'), findsOneWidget);
    expect(find.text('Isi kata sandi kamu.'), findsOneWidget);
  });

  testWidgets('kata sandi salah: pesan error berbahasa Indonesia', (
    tester,
  ) async {
    await jalankan(tester);
    await isiMasuk(tester, 'rina@montirgo.test', 'salah-sandi');
    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
  });

  testWidgets('pelanggan masuk → Beranda pelanggan dengan 4 tab', (
    tester,
  ) async {
    await jalankan(tester);
    await isiMasuk(tester, 'rina@montirgo.test', 'rahasia123');
    expect(find.text('Halo, Rina'), findsOneWidget);
    expect(find.text('Darurat'), findsOneWidget);
    for (final tab in ['Beranda', 'Pesanan', 'Garasi', 'Akun']) {
      expect(find.text(tab), findsWidgets);
    }
  });

  testWidgets('mitra terverifikasi masuk → Beranda mitra', (tester) async {
    await jalankan(tester);
    await isiMasuk(tester, 'budi@montirgo.test', 'rahasia123');
    expect(find.text('Halo, Budi'), findsOneWidget);
    expect(find.text('Pendapatan'), findsOneWidget);
  });

  testWidgets('mitra belum terverifikasi → Beranda Mitra Terkunci', (
    tester,
  ) async {
    await jalankan(tester, userIdAwal: dedi.id);
    expect(find.text('Pengajuan sedang ditinjau'), findsOneWidget);
    expect(find.text('Yang terjadi berikutnya'), findsOneWidget);
  });

  testWidgets('admin → daftar Verifikasi Mitra', (tester) async {
    await jalankan(tester, userIdAwal: admin.id);
    expect(find.text('Verifikasi Mitra'), findsOneWidget);
    expect(find.text('Dedi Kurniawan'), findsOneWidget);
  });

  testWidgets('sesi tersimpan: langsung ke beranda tanpa Masuk lagi', (
    tester,
  ) async {
    await jalankan(tester, userIdAwal: rina.id);
    expect(find.text('Halo, Rina'), findsOneWidget);
  });

  testWidgets('izin lokasi belum ada → layar Izin Lokasi, bisa pilih manual', (
    tester,
  ) async {
    await jalankan(
      tester,
      userIdAwal: rina.id,
      izin: IzinLokasi.belumDiizinkan,
    );
    expect(find.text('Izinkan akses lokasi'), findsOneWidget);

    await tester.tap(find.text('Pilih Lokasi Manual'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Lokasi di Peta'), findsOneWidget);

    // Tombol baru aktif setelah peta digeser ke lokasi pengguna.
    final pakai = find.widgetWithText(FilledButton, 'Pakai Lokasi Ini');
    expect(tester.widget<FilledButton>(pakai).onPressed, isNull);
    await tester.drag(find.byType(FlutterMap), const Offset(40, 60));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(pakai);
    await tester.pumpAndSettle();
    expect(find.text('Halo, Rina'), findsOneWidget);
    expect(find.text('Jl. Malioboro, Yogyakarta'), findsOneWidget);
  });

  testWidgets('izin lokasi diberikan dari dialog → Beranda', (tester) async {
    final (_, lokasi) = await jalankan(
      tester,
      userIdAwal: rina.id,
      izin: IzinLokasi.belumDiizinkan,
    );
    lokasi.izin =
        IzinLokasi.diizinkan; // pengguna menekan "Izinkan" di dialog Android
    await tester.tap(find.text('Izinkan Akses Lokasi'));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Rina'), findsOneWidget);
  });

  testWidgets('Keluar lewat tab Akun dengan konfirmasi → layar Masuk', (
    tester,
  ) async {
    await jalankan(tester, userIdAwal: rina.id);
    await tester.tap(find.text('Akun').last);
    await tester.pumpAndSettle();
    // Tombol Keluar ada di bawah menu Akun: gulir dulu di layar pendek.
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, 'Keluar'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari akun?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Akun Baru'), findsOneWidget);
  });

  testWidgets('Daftar sebagai Mitra Derek mengirim peran & tipe yang benar', (
    tester,
  ) async {
    final (authService, _) = await jalankan(tester);
    await tester.tap(find.text('Buat Akun Baru'));
    await tester.pumpAndSettle();

    expect(find.text('Tipe mitra'), findsNothing);
    await tester.tap(find.text('Mitra'));
    await tester.pumpAndSettle();
    expect(find.text('Tipe mitra'), findsOneWidget);
    await tester.tap(find.text('Derek'));
    await tester.pumpAndSettle();

    final kolom = find.byType(TextFormField);
    final tombolBuatAkun = find.widgetWithText(FilledButton, 'Buat Akun');
    await tester.enterText(kolom.at(0), 'Agus Pratama');
    await tester.enterText(kolom.at(1), '081234567890');
    await tester.enterText(kolom.at(2), 'agus@montirgo.test');
    await tester.enterText(kolom.at(3), 'pendek');
    await tester.scrollUntilVisible(
      tombolBuatAkun,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tombolBuatAkun);
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi minimal 8 karakter.'), findsOneWidget);
    expect(authService.daftarTerakhir, isNull);

    await tester.enterText(kolom.at(3), 'rahasia123');
    await tester.tap(tombolBuatAkun);
    await tester.pumpAndSettle();
    expect(
      find.text('Centang persetujuan Kebijakan Privasi untuk melanjutkan.'),
      findsOneWidget,
    );
    expect(authService.daftarTerakhir, isNull);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      tombolBuatAkun,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tombolBuatAkun);
    await tester.pumpAndSettle();
    expect(authService.daftarTerakhir?['peran'], UserRole.partner);
    expect(authService.daftarTerakhir?['tipeMitra'], PartnerType.towing);
  });

  testWidgets('tombol Demo tanpa DEMO_PASSWORD menjelaskan cara mengaturnya', (
    tester,
  ) async {
    await jalankan(tester);
    await tester.ensureVisible(find.text('Demo Pelanggan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Pelanggan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('DEMO_PASSWORD'), findsOneWidget);
  });
}
