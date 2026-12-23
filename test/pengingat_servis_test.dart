import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/catatan_servis.dart';
import 'package:montirgo/models/dealer.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/chip_pilihan.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Selasa 22 Des 2026, 09.30 WIB.
final _sekarang = DateTime.utc(2026, 12, 22, 2, 30);

final _oli = CatatanServis(
  paketId: 'p-oli-m',
  namaPaket: 'Ganti oli',
  intervalKm: 2000,
  km: 12450,
  tanggal: DateTime(2026, 12, 12),
);
const _servis = CatatanServis(
  paketId: 'p-servis-m',
  namaPaket: 'Servis berkala',
  intervalKm: 4000,
  km: 12450,
);

class Uji {
  final pesanan = FakeOrderService();
  final kendaraan = FakeVehicleService();
  late final dealer = FakeDealerService(kendaraan);
}

Future<void> bukaAplikasi(
  WidgetTester tester,
  Uji uji, {
  Size ukuran = const Size(411, 1500),
  double skala = 1,
}) async {
  tester.view.devicePixelRatio = 2.625;
  tester.view.physicalSize = ukuran * 2.625;
  tester.platformDispatcher.textScaleFactorTestValue = skala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'onboarding_sudah_dilihat': true});
  final prefs = await SharedPreferences.getInstance();
  final profil = FakeProfileService()..profil[rina.id] = rina;
  PetaOsm.tileAktif = false;
  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(FakeAuthService(userIdAwal: rina.id), profil),
      profil: profil,
      layanan: Layanan(
        katalog: FakeCatalogService(),
        kendaraan: uji.kendaraan,
        pesanan: uji.pesanan,
        mitra: FakeMitraService(),
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(),
        dealer: uji.dealer,
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: FakeNotificationService(),
      ),
      lokasi: FakeLocationService(IzinLokasi.diizinkan),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tekan(WidgetTester tester, Finder tujuan) async {
  await tester.ensureVisible(tujuan.last);
  await tester.pumpAndSettle();
  await tester.tap(tujuan.last);
  await tester.pumpAndSettle();
}

void dengan(String nama, Future<void> Function(WidgetTester) isi) =>
    testWidgets(nama, (t) => withClock(Clock.fixed(_sekarang), () => isi(t)));

void main() {
  group('CatatanServis', () {
    test('target km = km terakhir + jarak anjuran', () {
      expect(_oli.targetKm, 14450);
      expect(_servis.targetKm, 16450);
    });

    test('sudah waktunya hanya dari odometer yang tercatat', () {
      expect(_oli.sudahWaktunya(null), isFalse);
      expect(_oli.sudahWaktunya(14449), isFalse);
      expect(_oli.sudahWaktunya(14450), isTrue);
    });

    test('dibaca dari baris database', () {
      final c = CatatanServis.fromMap({
        'catalog_id': 'p1',
        'last_service_km': 5000,
        'last_service_date': '2026-12-01',
        'is_manual': true,
        'service_catalog': {'name': 'Ganti oli (mobil)', 'interval_km': 5000},
      });
      expect(c.namaPaket, 'Ganti oli');
      expect(c.targetKm, 10000);
      expect(c.tanggal, DateTime(2026, 12));
      expect(c.diisiSendiri, isTrue);
    });

    test('pengingat terdekat = target km paling kecil', () {
      Vehicle beat(List<CatatanServis> c) => Vehicle(
        id: 'v',
        type: VehicleType.motor,
        brand: 'Honda',
        model: 'Beat',
        plateNumber: 'AB 1',
        catatanServis: c,
      );
      expect(beat([_servis, _oli]).pengingatTerdekat, _oli);
      expect(beat(const []).pengingatTerdekat, isNull);
    });
  });

  dengan('Beranda → Pengingat → Jadwalkan: paket sudah terpilih', (
    tester,
  ) async {
    final uji = Uji()
      ..kendaraan.catatan = {
        'v-beat': [_oli, _servis],
      };
    await bukaAplikasi(tester, uji);
    await tekan(tester, find.text('Ganti oli di 14.450 km'));

    expect(find.text('Pengingat Servis'), findsOneWidget);
    expect(find.text('12.450 km'), findsOneWidget);
    expect(find.textContaining('Berikutnya di 14.450 km'), findsOneWidget);
    expect(find.textContaining('Berikutnya di 16.450 km'), findsOneWidget);
    expect(
      find.text('Terakhir: 12.450 km • 12 Des 2026 • tiap 2.000 km'),
      findsOneWidget,
    );
    expect(find.text('Terakhir: 12.450 km • tiap 4.000 km'), findsOneWidget);
    expect(find.text('Sudah waktunya'), findsNothing);
    // Dicatat dari servis selesai, jadi tidak bisa diubah sendiri.
    expect(find.text('Ubah Km'), findsNothing);

    await tekan(tester, find.text('Jadwalkan Servis')); // servis berkala
    expect(find.text('Mau diservis oleh siapa?'), findsOneWidget);
    await tekan(tester, find.text('Montir & Bengkel MontirGo'));
    expect(find.textContaining('Rp100.000'), findsWidgets); // 90rb + 10rb
  });

  dengan('riwayat: tanpa derek, servis dealer memakai tanggal selesai', (
    tester,
  ) async {
    final uji = Uji();
    Order pesanan(String id, String jenis, String kendala) => Order.fromMap({
      'id': id,
      'customer_id': rina.id,
      'vehicle_id': 'v-beat',
      'service_type': jenis,
      'package_id': 'p',
      'status': 'completed',
      'pickup_lat': -7.79,
      'pickup_lng': 110.37,
      'issue_category': kendala,
      'final_price': 31000,
      'payment_status': 'paid',
      'created_at': '2026-12-20T02:00:00Z',
      'completed_at': '2026-12-20T03:00:00Z',
    });
    uji.pesanan.pesanan.addAll({
      'o1': pesanan('o1', 'emergency', 'Ban bocor'),
      'o2': pesanan('o2', 'towing', 'Derek motor'),
    });
    final b = await uji.dealer.buat(
      PermintaanDealer(
        dealer: uji.dealer.dealer.first,
        kendaraan: uji.kendaraan.kendaraan.first,
        mode: ModeDealer.values.first,
        gratis: false,
        jadwal: FakeDealerService.jamWib(DateTime(2026, 12, 24), 9),
        lokasi: const LatLng(-7.79, 110.37),
      ),
    );
    await uji.dealer.lanjutkan(b.id);
    await uji.dealer.lanjutkan(b.id);
    await uji.dealer.lanjutkan(b.id, odometerKm: 12600);

    await bukaAplikasi(tester, uji);
    await tekan(tester, find.textContaining('Isi km servis terakhir'));
    expect(find.text('Servis di AHAZZ Sinar Jaya Motor'), findsOneWidget);
    expect(find.text('22 Des 2026 • 12.600 km'), findsOneWidget);
    expect(find.text('Ban bocor'), findsOneWidget);
    expect(find.text('Derek motor'), findsNothing);
  });

  dengan('odometer melewati target: "Waktunya ganti oli"', (tester) async {
    final uji = Uji()
      ..kendaraan.catatan = {
        'v-beat': [_oli],
      }
      ..kendaraan.odometer = {'v-beat': 14600};
    await bukaAplikasi(tester, uji);
    await tekan(tester, find.text('Waktunya ganti oli (sejak 14.450 km)'));
    expect(find.text('Sudah waktunya'), findsOneWidget);
    expect(find.text('Belum ada catatan'), findsOneWidget); // servis berkala
  });

  dengan('belum ada catatan: Isi Km satu paket, ubah, lalu hapus', (
    tester,
  ) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await tekan(
      tester,
      find.text('Isi km servis terakhir untuk melihat pengingat'),
    );
    expect(find.text('Belum dicatat'), findsOneWidget);
    expect(find.text('Belum ada catatan'), findsNWidgets(2));

    await tekan(tester, find.text('Isi Km'));
    expect(find.text('Servis berkala terakhir'), findsOneWidget);
    await tekan(tester, find.text('Simpan'));
    expect(find.text('Isi km servis terakhir.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, '11200');
    await tekan(tester, find.text('Pilih tanggal'));
    expect(find.text('Desember 2026'), findsOneWidget); // bahasa Indonesia
    await tekan(tester, find.text('10'));
    await tekan(tester, find.text('OKE'));
    expect(find.text('10 Des 2026'), findsOneWidget);
    await tekan(tester, find.text('Simpan'));

    expect(uji.kendaraan.catatan['v-beat']!.single.km, 11200);
    expect(find.textContaining('Berikutnya di 15.200 km'), findsOneWidget);
    expect(find.text('Belum ada catatan'), findsOneWidget);

    await tekan(tester, find.text('Ubah Km'));
    await tekan(tester, find.text('Hapus Catatan'));
    expect(uji.kendaraan.catatan['v-beat'], isEmpty);
    expect(find.text('Belum ada catatan'), findsNWidgets(2));
  });

  dengan('gagal menyimpan km: pesan tampil, sheet tetap terbuka', (
    tester,
  ) async {
    final uji = Uji()..kendaraan.gagalCatatan = true;
    await bukaAplikasi(tester, uji);
    await tekan(tester, find.textContaining('Isi km servis terakhir'));
    await tekan(tester, find.text('Isi Km'));
    await tester.enterText(find.byType(TextFormField).last, '11200');
    await tekan(tester, find.text('Simpan'));
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.textContaining('koneksi'), findsWidgets);
  });

  dengan('Garasi → Tambah Kendaraan dengan km servis terakhir', (tester) async {
    final uji = Uji()
      ..kendaraan.kendaraan = const []
      ..kendaraan.gagalCatatan = true;
    await bukaAplikasi(tester, uji);
    await tekan(tester, find.text('Garasi'));
    await tekan(tester, find.text('Tambah Kendaraan'));
    await tekan(tester, find.text('Pilih merek'));
    await tekan(tester, find.text('Honda'));
    Future<void> isi(String petunjuk, String teks) =>
        tester.enterText(find.widgetWithText(TextFormField, petunjuk), teks);
    await isi('Contoh: Beat Street', 'Beat');
    await isi('Contoh: AB 1234 XY', 'ab 1 x');
    await isi('Contoh: 11200', '8000');
    await tekan(tester, find.text('Simpan Kendaraan'));
    // Kendaraan tersimpan, km-nya gagal: coba lagi tidak menambah dua kali.
    expect(find.text('Simpan Kendaraan'), findsOneWidget);
    uji.kendaraan.gagalCatatan = false;
    await tekan(tester, find.text('Simpan Kendaraan'));

    expect(uji.kendaraan.kendaraan, hasLength(1));
    expect(find.text('Servis terakhir: 8.000 km'), findsOneWidget);
    await tekan(tester, find.text('Ganti oli di 10.000 km'));
    expect(find.textContaining('Berikutnya di 12.000 km'), findsOneWidget);
    expect(find.text('Ubah Km'), findsNWidgets(2));
  });

  dengan('ubah kendaraan: km tidak ditanya lagi bila sudah tercatat servis', (
    tester,
  ) async {
    final uji = Uji()
      ..kendaraan.catatan = {
        'v-beat': [_oli],
      };
    await bukaAplikasi(tester, uji);
    await tekan(tester, find.text('Garasi'));
    await tekan(tester, find.text('Honda Beat'));
    expect(find.text('Ubah Kendaraan'), findsOneWidget);
    expect(find.text('Servis Terakhir (opsional)'), findsNothing);
  });

  dengan('layar sempit dan huruf besar tidak meluap', (tester) async {
    final uji = Uji()
      ..kendaraan.catatan = {
        'v-beat': [_oli],
      }
      ..kendaraan.odometer = {'v-beat': 14600};
    await bukaAplikasi(tester, uji, ukuran: const Size(320, 640), skala: 1.5);
    await tester.dragUntilVisible(
      find.textContaining('Waktunya ganti oli'),
      find.byType(Scrollable).last,
      const Offset(0, -120),
    );
    await tekan(tester, find.textContaining('Waktunya ganti oli'));
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(ChipPilihan), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
