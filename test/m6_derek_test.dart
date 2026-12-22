import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/estimasi.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/providers/derek_provider.dart';
import 'package:montirgo/providers/order_aktif_mitra_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';

import 'fakes.dart';
import 'm6_servis_test.dart' show Uji, bukaAplikasi, tekan;

const _jemput = LatLng(-7.7956, 110.3695);
const _tujuan = LatLng(-7.7600, 110.3800);

/// Layar yang memantau status punya timer: jangan pumpAndSettle.
Future<void> tunggu(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 500));
}

DerekProvider buatForm({Order? lama, LatLng jemput = _jemput}) => DerekProvider(
  katalog: FakeCatalogService(),
  kendaraan: FakeVehicleService(),
  jemput: jemput,
  lama: lama,
);

OrderAktifMitraProvider buatMitra(FakeOrderService pesanan, Order o) =>
    OrderAktifMitraProvider(
      pesanan: pesanan,
      lokasi: FakeLocationService(IzinLokasi.diizinkan),
      notifikasi: FakeNotificationService(),
      order: o,
      partnerId: agus.id,
      posisiAwal: _jemput,
    );

void main() {
  group('Estimasi', () {
    test('contoh MASTER.md: 3,1 km = Rp196.500', () {
      final e = EstimasiDerek(
        tarifDasar: 150000,
        tarifPerKm: 15000,
        jarakKm: 3.1,
      );
      expect(e.biayaJarak, 46500);
      expect(e.total, 196500);
    });

    test('jarak yang ditagih sama dengan yang ditampilkan', () {
      final e = EstimasiDerek(
        tarifDasar: 150000,
        tarifPerKm: 15000,
        jarakKm: 8.4499,
      );
      expect(e.jarakKm, 8.4);
      expect(e.total, 276000);
    });
  });

  group('Form', () {
    test('tujuan wajib dan tidak boleh sama dengan titik jemput', () async {
      final form = buatForm();
      await form.muat();
      expect(form.permintaan(), isNull);
      form.ubahTujuan(_jemput);
      expect(form.tujuanTerlaluDekat, isTrue);
      expect(form.permintaan(), isNull);
      form.ubahTujuan(_tujuan, alamat: 'Bengkel');
      final p = form.permintaan()!;
      expect(p.kendaraan!.id, 'v-beat');
      expect(p.paket.serviceType, ServiceType.towing);
      expect(p.estimasi.total, greaterThan(150000));
    });

    test('jenis mobil tanpa mobil di Garasi = kendaraan lain', () async {
      final form = buatForm();
      await form.muat();
      form.pilihJenis(VehicleType.mobil);
      form.ubahTujuan(_tujuan);
      expect(form.permintaan()!.kendaraan, isNull);
      expect(form.permintaan()!.paket.vehicleType, VehicleType.mobil);
      form.pilihJenis(VehicleType.motor);
      expect(form.kendaraanDipilih!.id, 'v-beat');
    });

    test('Kendaraan lain tidak mengubah jenisnya', () async {
      final form = buatForm();
      await form.muat();
      form.pilihKendaraan(null);
      expect(form.jenisKendaraan, VehicleType.motor);
    });

    test('Pesan Lagi membawa tujuan lama', () async {
      final lama = FakeOrderService().tambahDerek();
      final form = buatForm(lama: lama);
      await form.muat();
      expect(form.alamatTujuan, 'Bengkel Sinar Jaya Motor');
      expect(form.permintaan(), isNotNull);
    });
  });

  test('order dibaca dari baris database', () {
    final o = Order.fromMap(const {
      'id': 'x',
      'customer_id': 'c',
      'service_type': 'towing',
      'package_id': 'p',
      'status': 'in_progress',
      'pickup_lat': -7.79,
      'pickup_lng': 110.37,
      'dropoff_lat': -7.76,
      'dropoff_lng': 110.38,
      'dropoff_address': 'Bengkel',
      'service_catalog': {'name': 'Derek motor', 'vehicle_type': 'motor'},
    });
    expect(o.titikDituju, const LatLng(-7.76, 110.38));
    expect(o.judulLengkap, 'Derek motor');
    expect(o.lengkapiDari(o).denganUlasan().dropoffAddress, 'Bengkel');
  });

  group('Pelanggan', () {
    testWidgets('Beranda → pilih tujuan → pesan → lacak', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Derek');
      expect(find.text('Belum dipilih'), findsOneWidget);
      FilledButton tombol() => tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Pesan Derek Sekarang'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(tombol().onPressed, isNull);

      await tekan(tester, 'Pilih');
      expect(find.text('Tujuan Derek'), findsOneWidget);
      expect(find.text('Geser peta sampai pin tepat di tujuan.'), findsOne);
      await tester.dragFrom(const Offset(200, 600), const Offset(0, 220));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tekan(tester, 'Antar ke Sini');
      expect(find.text('Estimasi total'), findsOneWidget);
      expect(find.text('Rp150.000'), findsOneWidget);

      await tekan(tester, 'Pesan Derek Sekarang');
      await tekan(tester, 'Tunai');
      await tester.tap(find.text('Pesan Derek').last); // di lembar bayar
      await tunggu(tester);
      await tunggu(tester);
      final p = uji.pesanan.derekDibuat.single;
      expect(p.tujuan.latitude, isNot(closeTo(p.jemput.latitude, 0.0005)));
      expect(find.text('Mencari derek terdekat…'), findsOneWidget);

      final id = uji.pesanan.pesanan.keys.single;
      uji.pesanan.terimaOlehMitra(id);
      await tunggu(tester);
      expect(find.text('Derek ditemukan!'), findsOneWidget);
      await tester.tap(find.text('Lacak Derek'));
      await tunggu(tester);
      await tunggu(tester);
      expect(find.text('Derek bersiap berangkat'), findsOneWidget);
      uji.pesanan.ubahOlehMitra(id, OrderStatus.inProgress);
      await tunggu(tester);
      expect(find.text('Kendaraanmu sedang diantar'), findsOneWidget);
      expect(find.textContaining('Diantar ke:'), findsOneWidget);
    });

    testWidgets('muat di HP kecil 360 dp dengan teks diperbesar', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await bukaAplikasi(tester, Uji(), rina, ukuran: const Size(360, 640));
      await tekan(tester, 'Derek');
      expect(find.text('Pesan Derek Sekarang'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('derek tidak ditemukan tidak menawarkan derek lagi', (
      tester,
    ) async {
      var waktu = DateTime(2026, 12, 22, 9, 30);
      await withClock(Clock(() => waktu), () async {
        final uji = Uji();
        final o = uji.pesanan.tambahDerek();
        await bukaAplikasi(tester, uji, rina);
        expect(find.text('Mencari derek…'), findsOneWidget);
        await tester.tap(find.text('Lihat').first);
        await tunggu(tester);
        await tunggu(tester);
        waktu = waktu.add(const Duration(minutes: 4));
        await tester.pump(const Duration(seconds: 1));
        await tunggu(tester);
        expect(uji.pesanan.pesanan[o.id]!.cancelReason, CancelReason.noPartner);
        expect(find.text('Belum ada derek yang tersedia'), findsOneWidget);
        expect(find.text('Pesan Derek'), findsNothing);
        expect(find.text('Cari Lagi'), findsOneWidget);
      });
    });
  });

  group('Mitra derek', () {
    testWidgets('kartu order menampilkan tujuan & jarak antar', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, agus);
      final o = uji.pesanan.tambahDerek();
      await tunggu(tester);
      await tunggu(tester);
      expect(find.text('Derek motor'), findsOneWidget);
      expect(
        find.text('Antar ±3,1 km • Bengkel Sinar Jaya Motor'),
        findsOneWidget,
      );
      expect(find.text('Rp176.850'), findsOneWidget); // 90% dari 196.500
      expect(o.partnerId, isNull);
      await tester.pumpWidget(const SizedBox());
    });

    test('posisi tetap dikirim selama mengantar, lalu berhenti', () async {
      final pesanan = FakeOrderService();
      final o = pesanan.tambahDerek();
      pesanan.terimaOlehMitra(o.id);
      final om = buatMitra(pesanan, pesanan.pesanan[o.id]!);
      expect(om.bergerak, isFalse);
      await om.majukan();
      expect(om.labelTombol, 'Sudah Dimuat, Antar ke Tujuan');
      expect(om.order.titikDituju, om.order.titikJemput);
      await om.majukan();
      expect(om.order.status, OrderStatus.inProgress);
      expect(om.bergerak, isTrue);
      expect(om.labelTombol, 'Sudah Sampai Tujuan');
      expect(om.order.titikDituju, _tujuan);
      om.mulaiSimulasi();
      expect(om.sedangSimulasi, isTrue);
      om.dispose();
    });

    testWidgets('setelah simulasi sampai tujuan, GPS tidak menimpa posisi', (
      tester,
    ) async {
      final pesanan = FakeOrderService();
      final o = pesanan.tambahDerek();
      pesanan.terimaOlehMitra(o.id);
      pesanan.ubahOlehMitra(o.id, OrderStatus.inProgress);
      final om = buatMitra(pesanan, pesanan.pesanan[o.id]!);
      await tester.pump();
      expect(pesanan.posisiTerkirim.last, _jemput); // GPS asli
      om.mulaiSimulasi();
      await tester.pump(const Duration(seconds: 31));
      expect(om.sedangSimulasi, isFalse);
      await tester.pump(const Duration(seconds: 12));
      expect(pesanan.posisiTerkirim.last.latitude, closeTo(-7.76, 1e-6));
      om.dispose();
    });

    test('Darurat berhenti mengirim posisi saat dikerjakan', () async {
      final pesanan = FakeOrderService();
      final o = pesanan.tambahOrderTerbuka();
      pesanan.terimaOlehMitra(o.id);
      final om = buatMitra(pesanan, pesanan.pesanan[o.id]!);
      await om.majukan();
      await om.majukan();
      expect(om.bergerak, isFalse);
      om.dispose();
    });
  });

  testWidgets('kamera ikut saat titik acuan berubah, bukan hanya mitra', (
    tester,
  ) async {
    PetaOsm.tileAktif = false;
    final peta = MapController();
    final kamera = PemaskanKamera(peta);
    await tester.pumpWidget(
      MaterialApp(
        home: PetaOsm(controller: peta, pusatAwal: _jemput),
      ),
    );
    kamera.ikuti(_jemput, _jemput);
    await tester.pump();
    final awal = peta.camera.center.latitude;
    kamera.ikuti(_tujuan, _jemput); // mitra diam, tujuan berganti
    await tester.pump();
    expect(peta.camera.center.latitude, greaterThan(awal + 0.01));
    expect(peta.camera.visibleBounds.contains(_tujuan), isTrue);
  });

  test('tombol Demo Derek memakai akun derek di seed', () {
    expect(AkunDemo.derek.email, 'demo.derek@montirgo.test');
  });

  test('sebutan mitra derek', () {
    expect(PartnerType.towing.label, 'Derek');
    expect(FakeOrderService().tambahDerek().labelStatus, 'Mencari Derek');
  });
}
