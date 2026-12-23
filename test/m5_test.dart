import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/format.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/catatan_servis.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/pendapatan.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/providers/garasi_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const avanza = Vehicle(
  id: 'v-avanza',
  type: VehicleType.mobil,
  brand: 'Toyota',
  model: 'Avanza',
  plateNumber: 'AB 5678 CD',
  freeServiceTotal: 4,
  freeServiceUsed: 1,
);

class UjiM5 {
  final pesanan = FakeOrderService();
  final kendaraan = FakeVehicleService();
}

/// Membuka aplikasi sebagai [akun] dengan layar HP tinggi (411 × 1400 dp).
Future<void> bukaAplikasi(WidgetTester tester, UjiM5 uji, Profile akun) async {
  tester.view.physicalSize = const Size(1080, 3675);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'onboarding_sudah_dilihat': true});
  final prefs = await SharedPreferences.getInstance();
  final profil = FakeProfileService()..profil[akun.id] = akun;
  PetaOsm.tileAktif = false;
  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(FakeAuthService(userIdAwal: akun.id), profil),
      profil: profil,
      layanan: Layanan(
        katalog: FakeCatalogService(),
        kendaraan: uji.kendaraan,
        pesanan: uji.pesanan,
        mitra: FakeMitraService(),
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(),
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: FakeNotificationService(),
      ),
      lokasi: FakeLocationService(IzinLokasi.diizinkan),
    ),
  );
  await tester.pumpAndSettle();
}

/// Tombol di navigasi bawah (nama tab bisa sama dengan judul layar).
Future<void> bukaTab(WidgetTester tester, String nama) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(nama)),
  );
  await tester.pumpAndSettle();
}

Order buatOrder(
  String id,
  String status, {
  DateTime? selesai,
  int? pendapatan,
  int? harga,
  bool dibayar = false,
  bool diulas = false,
  String jenis = 'emergency',
  String kendala = 'Ban bocor',
}) => Order.fromMap({
  'id': id,
  'customer_id': rina.id,
  'partner_id': status == 'searching' ? null : budi.id,
  'service_type': jenis,
  'package_id': 'p-ban-m',
  'status': status,
  'pickup_lat': -7.7960,
  'pickup_lng': 110.3700,
  'issue_category': kendala,
  'estimated_price': 31000,
  'final_price': harga,
  'partner_earning': pendapatan,
  'payment_status': dibayar ? 'paid' : 'unpaid',
  'search_expires_at': clock
      .now()
      .add(const Duration(minutes: 3))
      .toUtc()
      .toIso8601String(),
  'created_at': (selesai ?? clock.now()).toUtc().toIso8601String(),
  'completed_at': selesai?.toUtc().toIso8601String(),
  'service_catalog': {'name': 'Ban bocor (motor)', 'vehicle_type': 'motor'},
  'vehicles': {'brand': 'Honda', 'model': 'Beat', 'plate_number': 'AB 1234 XY'},
  'mitra': {'full_name': budi.fullName, 'rating_avg': 4.7},
  'reviews': diulas ? {'id': 'r-$id'} : null,
});

const oliBeat = CatatanServis(
  paketId: 'p-oli-m',
  namaPaket: 'Ganti oli',
  intervalKm: 2000,
  km: 12450,
);

void isiPesanan(UjiM5 uji, List<Order> daftar) {
  for (final o in daftar) {
    uji.pesanan.pesanan[o.id] = o;
  }
}

/// Menggeser kartu kendaraan ke kiri sampai dialog konfirmasi muncul.
Future<void> geserHapus(WidgetTester tester, String id) async {
  await tester.drag(find.byKey(ValueKey(id)), const Offset(-350, 0));
  await tester.pumpAndSettle();
}

void main() {
  group('Garasi', () {
    testWidgets('kartu: utama, servis terakhir, ganti oli, jatah gratis', (
      tester,
    ) async {
      final uji = UjiM5();
      uji.kendaraan
        ..kendaraan = [avanza, ...uji.kendaraan.kendaraan]
        ..catatan = {
          'v-beat': const [oliBeat],
        };
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');

      expect(find.text('Garasi Saya'), findsOneWidget);
      expect(find.text('Utama'), findsOneWidget);
      expect(find.text('Servis terakhir: 12.450 km'), findsOneWidget);
      expect(find.text('Ganti oli di 14.450 km'), findsOneWidget);
      expect(find.text('Belum ada catatan servis'), findsOneWidget);
      expect(find.text('Servis gratis: sisa 3'), findsOneWidget);
    });

    testWidgets('geser → Batal: kendaraan tetap ada', (tester) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');
      await geserHapus(tester, 'v-beat');
      expect(find.text('Hapus Honda Beat?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v-beat')), findsOneWidget);
      await tester.pump(kTundaHapus);
      expect(uji.kendaraan.dihapus, isEmpty);
    });

    testWidgets('geser → Hapus → Urungkan mengembalikan kendaraan', (
      tester,
    ) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');
      await geserHapus(tester, 'v-beat');
      await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v-beat')), findsNothing);
      expect(find.text('Garasi masih kosong'), findsOneWidget);

      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v-beat')), findsOneWidget);
      await tester.pump(kDurasiUrungkan * 2);
      expect(uji.kendaraan.dihapus, isEmpty);
    });

    testWidgets('tanpa Urungkan: dihapus permanen setelah SnackBar hilang', (
      tester,
    ) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');
      await geserHapus(tester, 'v-beat');
      await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(uji.kendaraan.dihapus, isEmpty);

      // Selama "Urungkan" masih terlihat, data belum boleh dihapus.
      var langkah = 0;
      while (find.text('Urungkan').evaluate().isNotEmpty && langkah++ < 100) {
        expect(uji.kendaraan.dihapus, isEmpty);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Urungkan'), findsNothing);
      await tester.pump(kTundaHapus);
      expect(uji.kendaraan.dihapus, ['v-beat']);
    });

    testWidgets('gagal dihapus di server: kendaraan kembali + pesan', (
      tester,
    ) async {
      final layanan = FakeVehicleService()..gagalHapus = true;
      final garasi = GarasiProvider(layanan);
      await garasi.muat();
      garasi.hapus(garasi.daftar.single);
      expect(garasi.daftar, isEmpty);
      await tester.pump(kTundaHapus);
      await tester.pump();
      expect(garasi.daftar.single.id, 'v-beat');
      expect(garasi.galat, contains('gagal dihapus'));
      garasi.dispose();
    });
  });

  group('Tambah Kendaraan', () {
    Finder kolom(String petunjuk) =>
        find.widgetWithText(TextFormField, petunjuk);

    Future<void> pilihMerek(WidgetTester tester, String merek) async {
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(merek).last);
      await tester.pumpAndSettle();
    }

    testWidgets('merek Lainnya ditulis sendiri; ganti jenis memilih ulang', (
      tester,
    ) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');
      await tester.tap(find.text('Tambah Kendaraan'));
      await tester.pumpAndSettle();
      await pilihMerek(tester, 'Yamaha');
      await tester.tap(find.text('Mobil'));
      await tester.pumpAndSettle();
      expect(find.text('Yamaha'), findsNothing);
      expect(find.text('Pilih merek'), findsOneWidget);

      await pilihMerek(tester, 'Lainnya');
      await tester.enterText(kolom('Tulis nama merek'), 'Mazda');
      await tester.enterText(kolom('Contoh: Avanza'), 'CX-5');
      await tester.enterText(kolom('Contoh: AB 1234 XY'), 'ab 1 zz');
      await tester.tap(find.text('Simpan Kendaraan'));
      await tester.pumpAndSettle();
      expect(uji.kendaraan.dataTerakhir!.brand, 'Mazda');
    });

    testWidgets('isian kosong ditolak', (tester) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');
      await tester.tap(find.text('Tambah Kendaraan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Kendaraan'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih merek kendaraan.'), findsOneWidget);
      expect(find.text('Isi model kendaraan.'), findsOneWidget);
      expect(find.text('Isi nomor polisi.'), findsOneWidget);
      expect(uji.kendaraan.dataTerakhir, isNull);
    });

    testWidgets('mobil jadi utama + jatah gratis; Beranda ikut berubah', (
      tester,
    ) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      expect(find.textContaining('Honda Beat'), findsWidgets);
      await bukaTab(tester, 'Garasi');
      await tester.tap(find.text('Tambah Kendaraan'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mobil'));
      await tester.pump();
      await pilihMerek(tester, 'Toyota');
      await tester.enterText(kolom('Contoh: Avanza'), 'Avanza');
      await tester.enterText(kolom('Contoh: 2021'), '1900');
      await tester.enterText(kolom('Contoh: AB 1234 XY'), ' ab 5678  cd ');
      await tester.tap(find.byType(Switch).first);
      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tambah total servis gratis'));
      await tester.tap(find.byTooltip('Tambah sudah dipakai'));
      await tester.pump();
      expect(find.textContaining('Sisa: 4 servis'), findsOneWidget);
      await tester.tap(find.text('Simpan Kendaraan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Isi tahun antara 1980'), findsOneWidget);

      await tester.enterText(kolom('Contoh: 2021'), '2024');
      await tester.tap(find.text('Simpan Kendaraan'));
      await tester.pumpAndSettle();

      final data = uji.kendaraan.dataTerakhir!;
      expect(data.type, VehicleType.mobil);
      expect(data.plateNumber, 'AB 5678 CD');
      expect(data.year, 2024);
      expect(data.freeServiceTotal, 5);
      expect(data.freeServiceUsed, 1);
      expect(data.freeServiceMaxKm, isNull);
      // Kembali ke Garasi: hanya satu kendaraan utama.
      expect(find.text('Garasi Saya'), findsOneWidget);
      expect(find.text('Utama'), findsOneWidget);
      expect(find.text('Servis gratis: sisa 4'), findsOneWidget);

      await bukaTab(tester, 'Beranda');
      expect(find.textContaining('Toyota Avanza'), findsWidgets);
      expect(find.textContaining('Honda Beat'), findsNothing);
    });

    testWidgets('ubah: isian terisi, switch jatah mati mengosongkan kolom', (
      tester,
    ) async {
      final uji = UjiM5()..kendaraan.kendaraan = const [avanza];
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Garasi');
      await tester.tap(find.byKey(const ValueKey('v-avanza')));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Kendaraan'), findsOneWidget);
      expect(find.text('AB 5678 CD'), findsWidgets);
      await tester.tap(find.text('Punya jatah servis gratis dari dealer?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(uji.kendaraan.dataTerakhir!.brand, 'Toyota');
      expect(uji.kendaraan.dataTerakhir!.freeServiceTotal, isNull);
      expect(uji.kendaraan.dataTerakhir!.freeServiceUsed, 0);
      expect(find.textContaining('Servis gratis'), findsNothing);
    });
  });

  testWidgets('Beranda: tombol Garasi berpindah tab', (tester) async {
    await bukaAplikasi(tester, UjiM5(), rina);
    await tester.tap(find.widgetWithText(TextButton, 'Garasi'));
    await tester.pumpAndSettle();
    expect(find.text('Garasi Saya'), findsOneWidget);
  });

  group('Pesanan', () {
    testWidgets('Berlangsung & Riwayat dipisah, tombol sesuai status', (
      tester,
    ) async {
      final uji = UjiM5();
      final lampau = DateTime(2026, 12, 12, 10);
      isiPesanan(uji, [
        buatOrder('jalan', 'on_the_way', kendala: 'Aki soak'),
        buatOrder('tagih', 'completed', selesai: lampau, harga: 40000),
        buatOrder(
          'belum-ulas',
          'completed',
          selesai: lampau,
          harga: 55000,
          dibayar: true,
          kendala: 'Mogok/mesin mati',
        ),
        buatOrder('batal', 'cancelled', kendala: 'Rem blong'),
      ]);
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Pesanan');

      expect(find.widgetWithText(FilledButton, 'Lacak'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Bayar'), findsOneWidget);
      expect(find.text('Total Rp40.000'), findsOneWidget);
      expect(find.text('Montir: Budi Santoso'), findsOneWidget);
      expect(find.text('Rem blong • Honda Beat'), findsNothing);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Mogok/mesin mati • Honda Beat'), findsOneWidget);
      expect(find.text('Rp55.000'), findsOneWidget);
      expect(find.text('Rem blong • Honda Beat'), findsOneWidget);
      expect(find.text('Beri Ulasan'), findsOneWidget);
      expect(find.text('Pesan Lagi'), findsNWidgets(2));
      expect(find.widgetWithText(FilledButton, 'Lacak'), findsNothing);
    });

    testWidgets('pesanan lama: Bayar membuka pilihan metode', (tester) async {
      final uji = UjiM5();
      final lampau = DateTime(2026, 12, 12, 10);
      isiPesanan(uji, [
        buatOrder('tagih', 'completed', selesai: lampau, harga: 40000),
      ]);
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Pesanan');
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      expect(find.text('Digital'), findsOneWidget);
    });

    testWidgets('Pesan Lagi membuka form Darurat', (tester) async {
      final uji = UjiM5();
      final lampau = DateTime(2026, 12, 12, 10);
      isiPesanan(uji, [
        buatOrder(
          'lama',
          'completed',
          selesai: lampau,
          harga: 55000,
          dibayar: true,
          diulas: true,
        ),
      ]);
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Pesanan');
      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Beri Ulasan'), findsNothing);
      await tester.tap(find.text('Pesan Lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Panggil Montir Darurat'), findsOneWidget);
    });

    testWidgets('dimuat ulang setiap tab dibuka', (tester) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, rina);
      await bukaTab(tester, 'Pesanan');
      expect(find.text('Tidak ada pesanan berjalan'), findsOneWidget);
      await bukaTab(tester, 'Beranda');
      isiPesanan(uji, [buatOrder('baru', 'accepted')]);
      await bukaTab(tester, 'Pesanan');
      expect(find.widgetWithText(FilledButton, 'Lacak'), findsOneWidget);
    });
  });

  group('RingkasanPendapatan', () {
    // Rabu, 23 Des 2026 pukul 12.00.
    final rabu = DateTime(2026, 12, 23, 12);
    Order selesai(String id, DateTime waktu, int pendapatan) =>
        buatOrder(id, 'completed', selesai: waktu, pendapatan: pendapatan);

    test('per hari, hari ini, dan minggu Senin–Minggu', () {
      final r = RingkasanPendapatan.dari([
        selesai('senin-dini', DateTime(2026, 12, 21), 10000),
        selesai('rabu-1', DateTime(2026, 12, 23, 8), 36000),
        selesai('rabu-2', DateTime(2026, 12, 23, 11), 27900),
        selesai('minggu-lalu', DateTime(2026, 12, 20, 23, 59), 99000),
        buatOrder('batal', 'cancelled', pendapatan: 5000),
        buatOrder('jalan', 'in_progress', pendapatan: 5000),
      ], rabu);
      expect(r.senin, DateTime(2026, 12, 21));
      expect(r.minggu, DateTime(2026, 12, 27));
      expect(r.harian, [10000, 0, 63900, 0, 0, 0, 0]);
      expect(r.mingguIni, 73900);
      expect(r.hariIni, 63900);
      expect(r.orderHariIni, 2);
      expect(r.selesai.map((o) => o.id), [
        'rabu-2',
        'rabu-1',
        'senin-dini',
        'minggu-lalu',
      ]);
    });

    test('dibanding minggu lalu sampai hari & jam yang sama', () {
      final r = RingkasanPendapatan.dari([
        selesai('ini', DateTime(2026, 12, 22, 9), 114000),
        selesai('lalu', DateTime(2026, 12, 15, 9), 100000),
        selesai('lalu-sesudah', DateTime(2026, 12, 18, 9), 500000),
        selesai('dua-minggu', DateTime(2026, 12, 8, 9), 500000),
      ], rabu);
      expect(r.mingguLalu, 100000);
      expect(r.perubahanPersen, 14);
    });

    test('tanpa pembanding atau data kosong', () {
      final r = RingkasanPendapatan.dari(const [], rabu);
      expect(r.perubahanPersen, isNull);
      expect(r.mingguIni, 0);
      expect(r.selesai, isEmpty);
    });
  });

  test('format rentang tanggal, jam singkat, dan ribuan', () {
    expect(
      formatRentangTanggal(DateTime(2026, 12, 21), DateTime(2026, 12, 27)),
      '21 – 27 Des 2026',
    );
    expect(
      formatRentangTanggal(DateTime(2026, 12, 28), DateTime(2027, 1, 3)),
      '28 Des – 3 Jan 2027',
    );
    expect(
      formatTanggalJamSingkat(DateTime(2026, 12, 17, 8, 5)),
      '17 Des • 08.05',
    );
    expect(formatDalamRibuan(36000), '36');
    expect(formatDalamRibuan(27900), '27,9');
    expect(formatDalamRibuan(1250000), '1.250');
  });

  group('Pendapatan mitra', () {
    testWidgets('kosong: total nol dan ajakan', (tester) async {
      await bukaAplikasi(tester, UjiM5(), budi);
      await bukaTab(tester, 'Pendapatan');
      expect(find.text('Rp0'), findsOneWidget);
      expect(find.text('Belum ada pendapatan minggu ini.'), findsOneWidget);
      expect(find.text('Belum ada order selesai'), findsOneWidget);
      expect(find.textContaining('dari minggu lalu'), findsNothing);
    });

    testWidgets('order yang baru selesai muncul saat tab dibuka', (
      tester,
    ) async {
      final uji = UjiM5();
      await bukaAplikasi(tester, uji, budi);
      isiPesanan(uji, [
        buatOrder(
          'baru',
          'completed',
          selesai: clock.now(),
          harga: 40000,
          pendapatan: 36000,
        ),
      ]);
      await bukaTab(tester, 'Pendapatan');
      expect(find.text('Rp36.000'), findsOneWidget);
      expect(find.text('Hari ini Rp36.000 • 1 order'), findsOneWidget);
      expect(find.text('+Rp36.000'), findsOneWidget);
      expect(find.text('Ban bocor • Honda Beat'), findsOneWidget);
      final grafik = tester.widget<BarChart>(find.byType(BarChart)).data;
      expect(grafik.barGroups, hasLength(7));
      expect(
        grafik.barGroups
            .map((g) => g.barRods.single.toY)
            .reduce((a, b) => a + b),
        36000,
      );

      await bukaTab(tester, 'Order');
      expect(find.text('+Rp36.000'), findsOneWidget);
    });

    testWidgets('muat di HP kecil 360 dp dengan teks diperbesar', (
      tester,
    ) async {
      final uji = UjiM5();
      isiPesanan(uji, [
        buatOrder(
          'besar',
          'completed',
          selesai: clock.now(),
          pendapatan: 1840000,
          kendala: 'Mogok/mesin mati',
        ),
      ]);
      await bukaAplikasi(tester, uji, budi);
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await bukaTab(tester, 'Pendapatan');
      expect(tester.takeException(), isNull);
      expect(find.text('Rp1.840.000'), findsOneWidget);
    });
  });

  group('Akun', () {
    testWidgets('pelanggan: profil, menu, dan Pengaturan tema', (tester) async {
      await bukaAplikasi(tester, UjiM5(), rina);
      await bukaTab(tester, 'Akun');
      expect(find.text('RW'), findsOneWidget);
      expect(find.text('Metode Pembayaran'), findsOneWidget);
      expect(find.text('versi 1.0.0'), findsOneWidget);
      await tester.tap(find.text('Tema, izin, privasi, dan hapus akun'));
      await tester.pumpAndSettle();
      expect(find.text('Tema Aplikasi'), findsOneWidget);
      await tester.tap(find.text('Gelap'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
    });

    testWidgets('mitra: radius, jenis kendaraan, dan rating', (tester) async {
      await bukaAplikasi(tester, UjiM5(), budi);
      await bukaTab(tester, 'Akun');
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('10 km'), findsOneWidget);
      expect(find.text('Motor, Mobil'), findsOneWidget);
      expect(find.text('Alamat Tersimpan'), findsNothing);
    });
  });
}
