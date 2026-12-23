import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/providers/layanan_mitra_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _semua = {
  'p-ban-m', 'p-aki-m', 'p-mogok-m', 'p-oli-m', 'p-servis-m', //
  'p-ban-c', 'p-aki-c', 'p-mogok-c', 'p-oli-c',
};

const _percobaan = Profile(
  id: 'u-budi',
  fullName: 'Budi Santoso',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.verified,
  isProbation: true,
);

class _Uji {
  final pesanan = FakeOrderService();
  final mitra = FakeMitraService();
  final katalog = FakeCatalogService();
}

Future<void> _tunggu(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _ketuk(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _tunggu(tester);
}

/// Membuka Akun → Layanan & Tarif sebagai [profil].
Future<_Uji> _buka(
  WidgetTester tester, {
  Profile profil = budiOnline,
  Set<String> layanan = _semua,
  Size ukuran = const Size(411, 1400),
  double skalaTeks = 1,
  void Function(_Uji uji)? sebelum,
}) async {
  tester.view.physicalSize = ukuran;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = skalaTeks;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({'onboarding_sudah_dilihat': true});
  final prefs = await SharedPreferences.getInstance();
  PetaOsm.tileAktif = false;
  final uji = _Uji()..mitra.layanan = layanan;
  sebelum?.call(uji);
  final profilPalsu = FakeProfileService()..profil[profil.id] = profil;
  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(FakeAuthService(userIdAwal: profil.id), profilPalsu),
      profil: profilPalsu,
      layanan: Layanan(
        katalog: uji.katalog,
        kendaraan: FakeVehicleService(),
        pesanan: uji.pesanan,
        mitra: uji.mitra,
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(),
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: FakeNotificationService(),
      ),
      lokasi: FakeLocationService(
        IzinLokasi.diizinkan,
        posisi: const LatLng(-7.7900, 110.3700),
      ),
    ),
  );
  await _tunggu(tester);
  await _ketuk(tester, find.text('Akun').last);
  await _ketuk(tester, find.text('Layanan & Tarif'));
  return uji;
}

Finder _baris(String nama) =>
    find.ancestor(of: find.text(nama), matching: find.byType(InkWell)).first;

Finder _saklar(String nama) =>
    find.descendant(of: _baris(nama), matching: find.byType(Switch));

bool _bisaSimpan(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Simpan Perubahan'),
        )
        .onPressed !=
    null;

void main() {
  group('LayananMitraProvider', () {
    Future<LayananMitraProvider> muat(
      Profile profil,
      Set<String> layanan, [
      FakeMitraService? mitra,
      FakeCatalogService? katalog,
    ]) async {
      final form = LayananMitraProvider(
        katalog: katalog ?? FakeCatalogService(),
        mitra: (mitra ?? FakeMitraService())..layanan = layanan,
        profil: profil,
      );
      await form.muat();
      return form;
    }

    test('paket motor dan mobil digabung, tanpa Derek untuk montir', () async {
      final form = await muat(budi, _semua);
      expect(form.layanan.map((l) => l.nama), [
        'Ban bocor',
        'Aki soak',
        'Mogok/mesin mati',
        'Ganti oli',
        'Servis berkala',
      ]);
      expect(form.paketDipilih, _semua);
      expect(form.berubah, isFalse);
    });

    test('kendaraan yang dilepas ikut melepas paketnya', () async {
      final form = await muat(budi, _semua);
      form.ubahKendaraan(VehicleType.mobil);
      expect(form.paketDipilih, {
        'p-ban-m', 'p-aki-m', 'p-mogok-m', 'p-oli-m', 'p-servis-m', //
      });
      expect(form.berubah, isTrue);
      form.ubahKendaraan(VehicleType.mobil); // dikembalikan
      expect(form.berubah, isFalse);
    });

    test('belum pernah memilih: semua menyala dan bisa disimpan', () async {
      final form = await muat(budi, const {});
      expect(form.paketDipilih, _semua);
      expect(form.berubah, isTrue);
      expect(await form.simpan(), isNull);
      expect(form.berubah, isFalse);
    });

    test('tanpa kendaraan atau layanan tidak bisa disimpan', () async {
      final form = await muat(budi, {'p-ban-m'});
      form.ubahLayanan(form.layanan.first, false);
      expect(form.kurang, 'Pilih minimal satu layanan.');
      form
        ..ubahKendaraan(VehicleType.motor)
        ..ubahKendaraan(VehicleType.mobil);
      expect(form.kurang, 'Pilih minimal satu jenis kendaraan.');
      expect(form.layanan, isNotEmpty); // daftar tetap terbaca
    });

    test('masa percobaan: layanan berat terkunci dan tidak disimpan', () async {
      final katalog = FakeCatalogService();
      katalog.paketPerJenis[VehicleType.motor] = [
        katalog.paketPerJenis[VehicleType.motor]!.first,
        const ServicePackage(
          id: 'p-mogok-m',
          serviceType: ServiceType.emergency,
          vehicleType: VehicleType.motor,
          name: 'Mogok/mesin mati (motor)',
          basePrice: 50000,
          pricePerKm: 3000,
          isLight: false,
        ),
      ];
      final form = await muat(_percobaan, _semua, null, katalog);
      final mogok = form.layanan.firstWhere((l) => l.nama.startsWith('Mogok'));
      expect(form.terkunci(mogok), isTrue);
      form.ubahLayanan(mogok, true);
      expect(form.menyala(mogok), isFalse);
      expect(form.paketDipilih, isNot(contains('p-mogok-m')));
    });

    test('derek: satu layanan, selalu menyala', () async {
      final form = await muat(agus, {'p-derek-motor', 'p-derek-mobil'});
      expect(form.layanan.single.nama, 'Derek');
      form.ubahKendaraan(VehicleType.mobil);
      expect(form.paketDipilih, {'p-derek-motor'});
    });
  });

  testWidgets('mengubah layanan dan kendaraan, lalu Akun ikut berubah', (
    tester,
  ) async {
    final uji = await _buka(tester);
    expect(find.text('Motor Rp25.000'), findsOneWidget);
    expect(find.text('Mobil Rp50.000'), findsWidgets);
    expect(find.text('kamu terima Rp22.500'), findsOneWidget);
    expect(_bisaSimpan(tester), isFalse);

    await _ketuk(tester, _saklar('Aki soak'));
    await _ketuk(tester, find.text('Mobil'));
    expect(find.text('Mobil Rp50.000'), findsNothing);
    await tester.drag(find.byType(Slider), const Offset(-600, 0));
    await _tunggu(tester);
    expect(_bisaSimpan(tester), isTrue);

    await _ketuk(tester, find.text('Simpan Perubahan'));
    expect(uji.mitra.layanan, {
      'p-ban-m', 'p-mogok-m', 'p-oli-m', 'p-servis-m', //
    });
    expect(uji.mitra.radiusTersimpan, 3);
    expect(uji.mitra.kendaraanTersimpan, {VehicleType.motor});
    expect(find.text('Layanan dan radius kerja disimpan.'), findsOneWidget);
    expect(find.text('3 km'), findsOneWidget); // tab Akun
    expect(find.text('Motor'), findsOneWidget);
  });

  testWidgets('order masuk langsung mengikuti layanan baru', (tester) async {
    final uji = await _buka(tester);
    await _ketuk(tester, _baris('Ban bocor')); // ketuk baris = saklar
    await _ketuk(tester, find.text('Simpan Perubahan'));
    await _ketuk(tester, find.text('Beranda'));
    uji.pesanan.tambahOrderTerbuka();
    await _tunggu(tester);
    expect(find.text('Order Masuk'), findsNothing);
    uji.pesanan.tambahOrderTerbuka(paketId: 'p-aki-m');
    await _tunggu(tester);
    expect(find.text('Order Masuk'), findsOneWidget);
  });

  testWidgets('gagal menyimpan: pilihan tetap ada dan bisa dicoba lagi', (
    tester,
  ) async {
    final uji = await _buka(tester, sebelum: (u) => u.mitra.gagalSimpan = true);
    await _ketuk(tester, _saklar('Aki soak'));
    await _ketuk(tester, find.text('Simpan Perubahan'));
    expect(find.textContaining('Tidak ada koneksi internet'), findsOneWidget);
    expect(tester.widget<Switch>(_saklar('Aki soak')).value, isFalse);
    expect(uji.mitra.layanan, _semua);

    uji.mitra.gagalSimpan = false;
    await _ketuk(tester, find.text('Simpan Perubahan'));
    expect(uji.mitra.layanan, isNot(contains('p-aki-m')));
  });

  testWidgets('kembali dengan perubahan: tanya dulu', (tester) async {
    final uji = await _buka(tester);
    await _ketuk(tester, _saklar('Aki soak'));
    await _ketuk(tester, find.byType(BackButton));
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await _ketuk(tester, find.text('Lanjut Mengatur'));
    expect(find.text('Simpan Perubahan'), findsOneWidget);
    await _ketuk(tester, find.byType(BackButton));
    await _ketuk(tester, find.text('Buang'));
    expect(find.text('Simpan Perubahan'), findsNothing);
    expect(uji.mitra.layanan, _semua);
  });

  testWidgets('gagal memuat: Coba Lagi', (tester) async {
    final uji = await _buka(tester, sebelum: (u) => u.katalog.gagalMuat = true);
    expect(find.text('Simpan Perubahan'), findsNothing);
    uji.katalog.gagalMuat = false;
    await _ketuk(tester, find.text('Coba Lagi'));
    expect(find.text('Ban bocor'), findsOneWidget);
  });

  testWidgets('derek: tarif per km tanpa saklar', (tester) async {
    await _buka(
      tester,
      profil: agus,
      layanan: const {'p-derek-motor', 'p-derek-mobil'},
    );
    expect(find.text('Motor Rp150.000 + Rp15.000/km'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    expect(find.textContaining('lokasi jemput'), findsOneWidget);
  });

  testWidgets('layar kecil dan huruf besar tidak meluap', (tester) async {
    await _buka(tester, ukuran: const Size(320, 640), skalaTeks: 1.5);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(find.textContaining('kamu terima'), findsOneWidget);
  });
}
