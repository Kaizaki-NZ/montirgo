import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/estimasi.dart';
import 'package:montirgo/core/uuid.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class UjiDarurat {
  UjiDarurat(this.pesanan, this.lokasi, this.kendaraan);

  final FakeOrderService pesanan;
  final FakeLocationService lokasi;
  final FakeVehicleService kendaraan;
}

/// Rina sudah masuk dan berada di Beranda.
Future<UjiDarurat> bukaBeranda(
  WidgetTester tester, {
  bool gpsGagal = false,
  bool garasiKosong = false,
}) async {
  // Layar HP tinggi (411 × 1400 dp) supaya seluruh sheet & form terlihat.
  tester.view.physicalSize = const Size(1080, 3675);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'onboarding_sudah_dilihat': true});
  final prefs = await SharedPreferences.getInstance();
  final authService = FakeAuthService(userIdAwal: rina.id);
  final profilService = FakeProfileService()..profil[rina.id] = rina;
  final lokasi = FakeLocationService(IzinLokasi.diizinkan);
  if (gpsGagal) lokasi.posisi = null;
  final kendaraan = FakeVehicleService();
  if (garasiKosong) kendaraan.kendaraan = const [];
  final pesanan = FakeOrderService();
  PetaOsm.tileAktif = false;

  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(authService, profilService),
      profil: profilService,
      layanan: Layanan(
        katalog: FakeCatalogService(),
        kendaraan: kendaraan,
        pesanan: pesanan,
        mitra: FakeMitraService(),
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(),
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: FakeNotificationService(),
      ),
      lokasi: lokasi,
    ),
  );
  await tester.pumpAndSettle();
  return UjiDarurat(pesanan, lokasi, kendaraan);
}

Future<void> bukaFormDanPilihBanBocor(WidgetTester tester) async {
  await tester.tap(find.text('Darurat'));
  await tester.pumpAndSettle();
  expect(find.text('Panggil Montir Darurat'), findsOneWidget);
  await tester.tap(find.text('Ban bocor'));
  await tester.pumpAndSettle();
}

/// Cari Montir → pilih cara bayar → pesanan dibuat.
Future<void> tekanCariMontir(
  WidgetTester tester, {
  String metode = 'Tunai',
}) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Cari Montir Terdekat'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(metode));
  await tester.pumpAndSettle();
  await tester.tap(
    find.text(metode == 'Digital' ? 'Bayar & Cari Montir' : 'Cari Montir'),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  group('estimasi Darurat', () {
    test('paket + Rp3.000 × km dibulatkan ke atas', () {
      const e = EstimasiDarurat(
        hargaPaket: 25000,
        tarifPerKm: 3000,
        jarakKm: 1.2,
      );
      expect(e.kmDitagih, 2);
      expect(e.biayaJarak, 6000);
      expect(e.total, 31000);
    });

    test('jarak pas km penuh tidak dibulatkan naik', () {
      const e = EstimasiDarurat(
        hargaPaket: 50000,
        tarifPerKm: 3000,
        jarakKm: 3.0,
      );
      expect(e.total, 59000);
    });

    test('belum ada mitra: hanya harga paket', () {
      const e = EstimasiDarurat(hargaPaket: 40000, tarifPerKm: 3000);
      expect(e.biayaJarak, 0);
      expect(e.total, 40000);
    });
  });

  test('uuidV4 berformat UUID versi 4 dan acak', () {
    final pola = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final a = uuidV4();
    expect(pola.hasMatch(a), isTrue, reason: a);
    expect(uuidV4(), isNot(a));
  });

  test('nama kendala dari nama paket katalog', () {
    expect(
      paketDarurat('x', 'Mogok / mesin mati', VehicleType.mobil, 1).namaKendala,
      'Mogok / mesin mati',
    );
  });

  test('Order.fromMap membaca angka numeric berbentuk string', () {
    final o = Order.fromMap({
      'id': 'o1',
      'customer_id': 'u1',
      'service_type': 'emergency',
      'package_id': 'p1',
      'status': 'on_the_way',
      'pickup_lat': -7.8,
      'pickup_lng': 110,
      'distance_km': '1.5',
      'cancel_reason': 'no_partner',
      'created_at': '2026-12-20T10:00:00Z',
    });
    expect(o.status, OrderStatus.onTheWay);
    expect(o.serviceType, ServiceType.emergency);
    expect(o.distanceKm, 1.5);
    expect(o.cancelReason, CancelReason.noPartner);
    expect(o.namaPaket, isNull);
  });

  test('Order.fromMap membaca nama paket & kendaraan dari relasi', () {
    final o = Order.fromMap({
      'id': 'o1',
      'customer_id': 'u1',
      'service_type': 'emergency',
      'package_id': 'p1',
      'status': 'searching',
      'pickup_lat': -7.8,
      'pickup_lng': 110,
      'created_at': '2026-12-20T10:00:00Z',
      'service_catalog': {'name': 'Ban bocor (motor)', 'vehicle_type': 'motor'},
      'vehicles': {'brand': 'Honda', 'model': 'Beat'},
    });
    expect(o.namaPaket, 'Ban bocor (motor)');
    expect(o.jenisKendaraan, VehicleType.motor);
    expect(o.namaKendaraan, 'Honda Beat');
    expect(o.judul, 'Ban bocor'); // tanpa keterangan jenis kendaraan

    // Baris realtime tanpa relasi mengambil info dari versi sebelumnya.
    final realtime = Order.fromMap({
      'id': 'o1',
      'customer_id': 'u1',
      'service_type': 'emergency',
      'package_id': 'p1',
      'status': 'accepted',
      'pickup_lat': -7.8,
      'pickup_lng': 110,
      'created_at': '2026-12-20T10:00:00Z',
    }).lengkapiDari(o);
    expect(realtime.status, OrderStatus.accepted);
    expect(realtime.jenisKendaraan, VehicleType.motor);
  });

  testWidgets('Beranda: peta, alamat, dan tiga pintu layanan', (tester) async {
    await bukaBeranda(tester);
    expect(find.text('Halo, Rina'), findsOneWidget);
    expect(find.text('Jl. Malioboro, Yogyakarta'), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    for (final pintu in ['Darurat', 'Servis Berkala', 'Derek']) {
      expect(find.text(pintu), findsOneWidget);
    }
    expect(find.text('Mencari montir…'), findsNothing);
    expect(find.text('Kendaraan Saya'), findsOneWidget);
    expect(find.text('Honda Beat'), findsOneWidget);
    expect(find.text('Riwayat Terakhir'), findsOneWidget);
    expect(find.textContaining('Belum ada riwayat'), findsOneWidget);
  });

  testWidgets('Beranda: Riwayat Terakhir menampilkan pesanan selesai', (
    tester,
  ) async {
    final uji = await bukaBeranda(tester);
    uji.pesanan.riwayat = Order(
      id: 'o-lama',
      customerId: rina.id,
      serviceType: ServiceType.routine,
      packageId: 'p-oli',
      status: OrderStatus.completed,
      pickupLat: -7.8,
      pickupLng: 110.4,
      finalPrice: 85000,
      createdAt: DateTime(2026, 12, 12),
      completedAt: DateTime(2026, 12, 12, 10),
      relasi: const RelasiOrder(
        namaPaket: 'Ganti Oli & Cek Rem',
        namaKendaraan: 'Honda Beat',
      ),
    );
    // Muat ulang ringkasan Beranda: buka form lalu kembali.
    await tester.tap(find.text('Darurat'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Ganti Oli & Cek Rem'), findsOneWidget);
    expect(find.text('Honda Beat • 12 Des 2026'), findsOneWidget);
    expect(find.text('Rp85.000'), findsOneWidget);
    expect(find.text('Selesai'), findsOneWidget);
  });

  testWidgets('GPS gagal: banner + Pilih di Peta, tanpa lokasi bawaan', (
    tester,
  ) async {
    await bukaBeranda(tester, gpsGagal: true);
    expect(find.textContaining('Lokasi belum ditemukan'), findsOneWidget);
    expect(find.text('Pilih di Peta'), findsOneWidget);
    expect(find.text('Lokasi belum ditentukan'), findsOneWidget);

    // Darurat tanpa lokasi mengarahkan ke Pilih Lokasi di Peta.
    await tester.tap(find.text('Darurat'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Lokasi di Peta'), findsOneWidget);
  });

  testWidgets(
    'form Darurat: estimasi lalu pesanan dibuat berstatus searching',
    (tester) async {
      final uji = await bukaBeranda(tester);
      await bukaFormDanPilihBanBocor(tester);

      // Ban bocor motor Rp25.000 + 2 km × Rp3.000 (1,2 km dibulatkan ke atas).
      expect(find.text('Rp25.000'), findsOneWidget);
      expect(find.text('Rp6.000'), findsOneWidget);
      expect(find.text('Rp31.000'), findsOneWidget);
      expect(find.text('Honda Beat'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Di depan minimarket');
      await tekanCariMontir(tester);

      expect(uji.pesanan.dibuat, hasLength(1));
      final p = uji.pesanan.dibuat.single;
      expect(p.paket.id, 'p-ban-m');
      expect(p.kendaraan?.id, 'v-beat');
      expect(p.catatan, 'Di depan minimarket');
      expect(p.alamat, 'Jl. Malioboro, Yogyakarta');
      expect(uji.pesanan.pesanan.values.single.status, OrderStatus.searching);

      expect(
        find.text(
          'Kami cari sampai 3 menit. Siapkan uang tunai untuk dibayar ke '
          'montir setelah selesai.',
        ),
        findsOneWidget,
      );
      expect(find.text('Mencari montir terdekat…'), findsOneWidget);
      expect(find.text('Motor • Ban bocor'), findsOneWidget);
      expect(find.text('Estimasi Rp31.000'), findsOneWidget);
      expect(find.text('3:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('2:5'), findsOneWidget);
    },
  );

  testWidgets('tombol Mobil memakai paket mobil (tidak ada mobil di Garasi)', (
    tester,
  ) async {
    await bukaBeranda(tester);
    await bukaFormDanPilihBanBocor(tester);
    expect(find.text('Honda Beat'), findsOneWidget);
    await tester.tap(find.text('Mobil'));
    await tester.pumpAndSettle();
    // Kendala yang sama tetap terpilih, harga ikut paket mobil.
    expect(find.text('Rp50.000'), findsOneWidget);
    expect(find.text('Rp56.000'), findsOneWidget);
    // Garasi hanya punya motor: daftar kendaraan disembunyikan.
    expect(find.text('Honda Beat'), findsNothing);
  });

  testWidgets('garasi kosong: pilih Motor/Mobil langsung', (tester) async {
    await bukaBeranda(tester, garasiKosong: true);
    await tester.tap(find.text('Darurat'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Belum ada kendaraan di Garasi'),
      findsOneWidget,
    );
    expect(find.text('Motor'), findsOneWidget);
    expect(find.text('Mobil'), findsOneWidget);
  });

  testWidgets('belum ada mitra di sekitar: biaya jarak dihitung nanti', (
    tester,
  ) async {
    final uji = await bukaBeranda(tester);
    uji.pesanan.jarakMitra = null;
    await bukaFormDanPilihBanBocor(tester);
    expect(find.text('Dihitung nanti'), findsOneWidget);
    expect(find.textContaining('Belum ada montir online'), findsOneWidget);
  });

  testWidgets('Batalkan Pencarian: alasan wajib, lalu Dibatalkan', (
    tester,
  ) async {
    final uji = await bukaBeranda(tester);
    await bukaFormDanPilihBanBocor(tester);
    await tekanCariMontir(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Batalkan Pencarian'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Batalkan pesanan?'), findsOneWidget);

    final konfirmasi = find.widgetWithText(TextButton, 'Ya, Batalkan');
    expect(
      tester.widget<TextButton>(konfirmasi).onPressed,
      isNull,
      reason: 'alasan belum dipilih',
    );
    await tester.tap(find.text('Terlalu lama menunggu'));
    await tester.pump();
    await tester.tap(konfirmasi);
    await tester.pump(const Duration(milliseconds: 400));

    final o = uji.pesanan.pesanan.values.single;
    expect(o.status, OrderStatus.cancelled);
    expect(o.cancelReason, CancelReason.customer);
    expect(o.cancelNote, 'Terlalu lama menunggu');
    expect(find.text('Pesanan dibatalkan'), findsOneWidget);
  });

  testWidgets('3 menit tanpa mitra → Tidak Ditemukan, lalu Cari Lagi', (
    tester,
  ) async {
    final uji = await bukaBeranda(tester);
    await bukaFormDanPilihBanBocor(tester);
    await tekanCariMontir(tester);

    await tester.pump(const Duration(minutes: 3, seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Belum ada montir yang tersedia'), findsOneWidget);
    expect(find.textContaining('tidak dikenai biaya'), findsOneWidget);
    expect(find.text('Perluas Radius'), findsNothing);
    expect(uji.pesanan.pesanan['o-1']!.cancelReason, CancelReason.noPartner);

    await tester.tap(find.widgetWithText(FilledButton, 'Cari Lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(uji.pesanan.pesanan['o-2']!.status, OrderStatus.searching);
    expect(find.text('3:00'), findsOneWidget);
  });

  testWidgets('mitra menerima → Lacak → selesai (Tunai) → Kirim Ulasan', (
    tester,
  ) async {
    final uji = await bukaBeranda(tester);
    await bukaFormDanPilihBanBocor(tester);
    await tekanCariMontir(tester);

    uji.pesanan.terimaOlehMitra('o-1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Montir ditemukan!'), findsOneWidget);

    await tester.tap(find.text('Lacak Montir'));
    await tester.pumpAndSettle();
    expect(find.text('Montir bersiap berangkat'), findsOneWidget);
    expect(find.text('Batalkan Pesanan'), findsOneWidget);

    uji.pesanan.ubahOlehMitra('o-1', OrderStatus.onTheWay);
    await tester.pump();
    await uji.pesanan.kirimPosisi('o-1', 'u-budi', const LatLng(-7.80, 110.37));
    await tester.pump();
    expect(find.textContaining('Montir tiba ±'), findsOneWidget);

    uji.pesanan.ubahOlehMitra('o-1', OrderStatus.inProgress);
    await tester.pump();
    expect(find.text('Montir sedang mengerjakan'), findsOneWidget);
    expect(find.text('Batalkan Pesanan'), findsNothing);

    uji.pesanan.ubahStatus('o-1', OrderStatus.completed, hargaFinal: 40000);
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran & Ulasan'), findsOneWidget);
    expect(find.text('Rp40.000'), findsOneWidget);
    expect(find.textContaining('lebih dari 20%'), findsOneWidget);

    // Tunai sudah diterima montir saat ia menekan Selesaikan.
    expect(uji.pesanan.pesanan['o-1']!.sudahDibayar, isTrue);
    final kirim = find.widgetWithText(FilledButton, 'Kirim Ulasan');
    expect(tester.widget<FilledButton>(kirim).onPressed, isNull);
    await tester.tap(find.byTooltip('5 bintang'));
    await tester.pump();
    await tester.tap(kirim);
    await tester.pumpAndSettle();

    expect(find.text('Terima kasih!'), findsOneWidget);
    expect(uji.pesanan.ulasan.single.$2, 5);
  });

  testWidgets('kembali dari Mencari: kartu Pesanan Aktif di Beranda', (
    tester,
  ) async {
    await bukaBeranda(tester);
    await bukaFormDanPilihBanBocor(tester);
    await tekanCariMontir(tester);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Mencari montir…'), findsOneWidget);
    expect(find.text('Ban bocor • Estimasi Rp31.000'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Lihat'), findsOneWidget);
  });
}
