import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/providers/order_aktif_mitra_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class UjiMitra {
  UjiMitra(this.pesanan, this.mitra, this.notifikasi, this.lokasi);

  final FakeOrderService pesanan;
  final FakeMitraService mitra;
  final FakeNotificationService notifikasi;
  final FakeLocationService lokasi;
}

/// Membuka aplikasi sebagai Budi (mitra terverifikasi).
Future<UjiMitra> bukaBerandaMitra(
  WidgetTester tester, {
  bool online = false,
}) async {
  SharedPreferences.setMockInitialValues({'onboarding_sudah_dilihat': true});
  final prefs = await SharedPreferences.getInstance();
  final profil = FakeProfileService()
    ..profil[budi.id] = online ? budiOnline : budi;
  final pesanan = FakeOrderService();
  final mitra = FakeMitraService();
  final notifikasi = FakeNotificationService();
  final lokasi = FakeLocationService(
    IzinLokasi.diizinkan,
    posisi: const LatLng(-7.7900, 110.3700),
  );
  PetaOsm.tileAktif = false;

  await tester.pumpWidget(
    MontirGoApp(
      prefs: prefs,
      auth: AuthProvider(FakeAuthService(userIdAwal: budi.id), profil),
      profil: profil,
      layanan: Layanan(
        katalog: FakeCatalogService(),
        kendaraan: FakeVehicleService(),
        pesanan: pesanan,
        mitra: mitra,
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(),
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: notifikasi,
      ),
      lokasi: lokasi,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return UjiMitra(pesanan, mitra, notifikasi, lokasi);
}

void main() {
  testWidgets('offline: penjelasan dan Mulai Terima Order', (tester) async {
    final uji = await bukaBerandaMitra(tester);
    expect(find.text('Siap Terima Order'), findsOneWidget);
    expect(find.text('Kamu sedang offline'), findsOneWidget);

    await tester.tap(find.text('Mulai Terima Order'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(uji.mitra.online[budi.id], isTrue);
    expect(find.text('Menunggu order masuk…'), findsOneWidget);
  });

  testWidgets('order masuk: pendapatan 90%, jarak, hitung mundur 30 detik', (
    tester,
  ) async {
    final uji = await bukaBerandaMitra(tester, online: true);
    uji.pesanan.tambahOrderTerbuka(harga: 31000);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Order Masuk'), findsOneWidget);
    expect(find.text('Motor • Ban bocor'), findsOneWidget);
    expect(find.text('Rp27.900'), findsOneWidget); // 31.000 − 10%
    expect(find.textContaining('dari kamu'), findsOneWidget);
    expect(find.text('0:30'), findsOneWidget);
    expect(uji.notifikasi.tampil.single, contains('Order Darurat masuk'));

    // Waktu habis: order otomatis ditolak (hilang dari daftar).
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('Order Masuk'), findsNothing);
    expect(find.text('Menunggu order masuk…'), findsOneWidget);
  });

  testWidgets(
    'order di luar radius: hitung mundur baru mulai saat mitra dekat',
    (tester) async {
      final uji = await bukaBerandaMitra(tester, online: true);
      uji.lokasi.posisi = const LatLng(-6.2, 106.8); // ratusan km jauhnya
      await tester.pump(const Duration(seconds: 31)); // posisi diperbarui
      uji.pesanan.tambahOrderTerbuka();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Order Masuk'), findsNothing);
      expect(uji.notifikasi.tampil, isEmpty);

      // Lebih dari 30 detik kemudian mitra sudah berada di dekat pelanggan.
      await tester.pump(const Duration(seconds: 35));
      uji.lokasi.posisi = const LatLng(-7.7956, 110.3695);
      for (var i = 0; i < 31; i++) {
        await tester.pump(const Duration(seconds: 1));
        if (find.text('Order Masuk').evaluate().isNotEmpty) break;
      }
      expect(find.text('Order Masuk'), findsOneWidget);
      expect(find.text('0:30'), findsOneWidget);
      expect(uji.notifikasi.tampil, hasLength(1));
    },
  );

  testWidgets('ikon status bar terbaca lagi setelah header navy', (
    tester,
  ) async {
    Brightness? ikon() => SystemChrome.latestStyle?.statusBarIconBrightness;
    await bukaBerandaMitra(tester, online: true);
    expect(ikon(), Brightness.dark);
    await tester.tap(find.text('Pendapatan'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(ikon(), Brightness.light);
    await tester.tap(find.text('Beranda'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(ikon(), Brightness.dark);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Tolak menyembunyikan order', (tester) async {
    final uji = await bukaBerandaMitra(tester, online: true);
    uji.pesanan.tambahOrderTerbuka();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Tolak'));
    await tester.pump();
    expect(find.text('Order Masuk'), findsNothing);
  });

  testWidgets('Terima → Order Aktif → Berangkat → Sudah Sampai', (
    tester,
  ) async {
    final uji = await bukaBerandaMitra(tester, online: true);
    final o = uji.pesanan.tambahOrderTerbuka();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Terima'));
    await tester.pumpAndSettle();
    expect(uji.pesanan.pesanan[o.id]!.status, OrderStatus.accepted);
    expect(find.text('Rina Wulandari'), findsOneWidget);
    expect(find.text('Buka Navigasi'), findsOneWidget);

    await tester.tap(find.text('Berangkat ke Lokasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(uji.pesanan.pesanan[o.id]!.status, OrderStatus.onTheWay);
    expect(uji.pesanan.posisiTerkirim, isNotEmpty);
    expect(find.text('Demo: Simulasi Perjalanan'), findsOneWidget);

    await tester.tap(find.text('Sudah Sampai, Mulai Kerjakan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(uji.pesanan.pesanan[o.id]!.status, OrderStatus.inProgress);
    expect(find.text('Batalkan Order'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Selesai'), findsOneWidget);
  });

  testWidgets('order sudah diambil mitra lain: SnackBar', (tester) async {
    final uji = await bukaBerandaMitra(tester, online: true);
    final o = uji.pesanan.tambahOrderTerbuka();
    await tester.pump(const Duration(milliseconds: 500));
    uji.pesanan.terimaOlehMitra(o.id); // mitra lain lebih cepat
    await tester.tap(find.text('Terima'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Order sudah diambil mitra lain.'), findsOneWidget);
  });

  testWidgets('simulasi perjalanan: 30 langkah sampai di pelanggan', (
    tester,
  ) async {
    {
      final pesanan = FakeOrderService();
      final o = pesanan.tambahOrderTerbuka();
      pesanan.terimaOlehMitra(o.id);
      pesanan.ubahOlehMitra(o.id, OrderStatus.onTheWay);
      final om = OrderAktifMitraProvider(
        pesanan: pesanan,
        lokasi: FakeLocationService(IzinLokasi.diizinkan, posisi: null),
        notifikasi: FakeNotificationService(),
        order: pesanan.pesanan[o.id]!,
        partnerId: budi.id,
      );
      om.mulaiSimulasi();
      await tester.pump(const Duration(seconds: 31));
      expect(om.sedangSimulasi, isFalse);
      final akhir = pesanan.posisiTerkirim.last;
      expect(akhir.latitude, closeTo(o.pickupLat, 1e-9));
      expect(akhir.longitude, closeTo(o.pickupLng, 1e-9));
      om.dispose();
    }
  });

  test('selesai: harga final & potongan 10% dari database', () async {
    final pesanan = FakeOrderService();
    final o = pesanan.tambahOrderTerbuka();
    pesanan.terimaOlehMitra(o.id);
    pesanan.ubahOlehMitra(o.id, OrderStatus.inProgress);
    final om = OrderAktifMitraProvider(
      pesanan: pesanan,
      lokasi: FakeLocationService(IzinLokasi.diizinkan),
      notifikasi: FakeNotificationService(),
      order: pesanan.pesanan[o.id]!,
      partnerId: budi.id,
    );
    final ok = await om.selesai(
      foto: Uint8List.fromList([1, 2, 3]),
      hargaFinal: 45000,
    );
    expect(ok, isTrue);
    expect(om.order.status, OrderStatus.completed);
    expect(om.order.finalPrice, 45000);
    om.dispose();
  });

  test('Order.estimasiPendapatanMitra dan hargaJauhDariEstimasi', () {
    final o = Order.fromMap({
      'id': 'x',
      'customer_id': 'c',
      'service_type': 'emergency',
      'package_id': 'p',
      'status': 'completed',
      'pickup_lat': 0,
      'pickup_lng': 0,
      'estimated_price': 50000,
      'final_price': 61000,
      'payment_status': 'paid',
      'payment_method': 'digital',
      'reviews': {'id': 'r'},
      'mitra': {
        'full_name': 'Budi',
        'rating_avg': '4.67',
        'partner_type': 'montir',
      },
    });
    expect(o.estimasiPendapatanMitra, 45000);
    expect(o.hargaJauhDariEstimasi, isTrue);
    expect(o.sudahDibayar, isTrue);
    expect(o.paymentMethod, PaymentMethod.digital);
    expect(o.relasi.punyaUlasan, isTrue);
    expect(o.relasi.ratingMitra, closeTo(4.67, 1e-9));
  });
}
