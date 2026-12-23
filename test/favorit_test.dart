import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/mitra_favorit.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/providers/favorit_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/chip_pilihan.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Selasa 22 Des 2026, 09.30 WIB.
final _sekarang = DateTime.utc(2026, 12, 22, 2, 30);

class Uji {
  Uji([List<MitraFavorit> awal = const []])
    : favorit = FakeFavoritService(awal);

  final FakeFavoritService favorit;
  final pesanan = FakeOrderService();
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
        kendaraan: FakeVehicleService(),
        pesanan: uji.pesanan,
        mitra: FakeMitraService(),
        chat: FakeChatService(),
        pendaftaran: FakePendaftaranService(),
        dealer: FakeDealerService(),
        favorit: uji.favorit,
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

Future<void> bukaTab(WidgetTester tester, String nama) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(nama)),
  );
  await tester.pumpAndSettle();
}

/// Mengisi Booking (layar 40) lalu membuka Pilih Mitra (layar 14).
Future<void> isiBooking(WidgetTester tester) async {
  await tekan(tester, find.text('Ganti oli'));
  final hari = find.descendant(
    of: find.byType(ChipPilihan),
    matching: find.textContaining('23'),
  );
  await tekan(tester, hari);
  await tekan(tester, find.text('10.00'));
  await tekan(tester, find.text('Pilih Mitra'));
}

Order _selesai() => Order.fromMap({
  'id': 'o1',
  'customer_id': rina.id,
  'partner_id': 'u-budi',
  'service_type': 'emergency',
  'package_id': 'p',
  'status': 'completed',
  'pickup_lat': -7.79,
  'pickup_lng': 110.37,
  'issue_category': 'Ban bocor',
  'final_price': 31000,
  'payment_status': 'paid',
  'payment_method': 'cash',
  'created_at': '2026-12-20T02:00:00Z',
  'completed_at': '2026-12-20T03:00:00Z',
  'service_catalog': {'name': 'Ban bocor (motor)', 'vehicle_type': 'motor'},
  'mitra': {
    'full_name': 'Budi Santoso',
    'phone': '0812',
    'rating_avg': 4.67,
    'partner_type': 'montir',
  },
});

final _simpanBudi = find.byTooltip('Simpan Budi Santoso sebagai favorit');
final _hapusBudi = find.byTooltip('Hapus Budi Santoso dari favorit');

void dengan(String nama, Future<void> Function(WidgetTester) isi) =>
    testWidgets(nama, (t) => withClock(Clock.fixed(_sekarang), () => isi(t)));

void main() {
  test('dibaca dari baris my_favorites', () {
    final m = MitraFavorit.fromMap({
      'id': 'm1',
      'full_name': 'Bengkel Joko',
      'partner_type': 'bengkel',
      'rating_avg': 4.9,
      'rating_count': 10,
      'is_available': true,
    });
    expect(m.tipe, PartnerType.bengkel);
    expect(m.bisaDipesan, isTrue);
    expect(budiFavorit.bisaDipesan, isTrue);
    expect(agusFavorit.bisaDipesan, isFalse, reason: 'derek dicari terdekat');
  });

  group('FavoritProvider', () {
    test('gagal menyimpan: hati kembali seperti semula', () async {
      final layanan = FakeFavoritService()..galat = Exception('x');
      final f = FavoritProvider(layanan)..gantiAkun('a');
      final hasil = f.ubah('u-budi');
      expect(f.adalah('u-budi'), isTrue, reason: 'langsung berubah');
      expect(await hasil, isNotNull);
      expect(f.adalah('u-budi'), isFalse);
    });

    test('daftar yang datang terlambat tidak menimpa hati baru', () async {
      final layanan = FakeFavoritService(const [agusFavorit])
        ..tahanDaftar = Completer();
      final f = FavoritProvider(layanan)..gantiAkun('a');
      final muat = f.muat();
      await f.ubah('u-budi');
      layanan.tahanDaftar!.complete();
      await muat;
      expect(f.adalah('u-budi'), isTrue);
      expect(f.adalah('u-agus'), isTrue);
    });

    test('ganti akun mengosongkan favorit, hasil lama diabaikan', () async {
      final layanan = FakeFavoritService(const [budiFavorit])
        ..tahanDaftar = Completer();
      final f = FavoritProvider(layanan)..gantiAkun('a');
      final muat = f.muat();
      f.gantiAkun('b');
      layanan.tahanDaftar!.complete();
      await muat;
      expect(f.adalah('u-budi'), isFalse);
      expect(f.daftar, isNull);
      await f.muat();
      expect(f.adalah('u-budi'), isTrue);
    });
  });

  dengan('Riwayat: simpan mitra, lalu muncul di Akun → Mitra Favorit', (
    tester,
  ) async {
    final uji = Uji();
    uji.pesanan.pesanan['o1'] = _selesai();
    await bukaAplikasi(tester, uji);
    await bukaTab(tester, 'Pesanan');
    await tekan(tester, find.text('Riwayat'));
    await tekan(tester, _simpanBudi);
    expect(uji.favorit.favorit, ['u-budi']);
    expect(_hapusBudi, findsOneWidget);

    await bukaTab(tester, 'Akun');
    await tekan(tester, find.text('Mitra Favorit'));
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);

    // Dilepas: kartunya tetap ada supaya salah tekan bisa dibatalkan.
    await tekan(tester, _hapusBudi);
    expect(uji.favorit.favorit, isEmpty);
    await tekan(tester, _simpanBudi);
    expect(uji.favorit.favorit, ['u-budi']);
  });

  dengan('Mitra Favorit → Pesan: mitranya teratas di Pilih Mitra', (
    tester,
  ) async {
    const joko = MitraFavorit(
      id: 'u-joko',
      nama: 'Bengkel Joko',
      tipe: PartnerType.bengkel,
      tersedia: true,
    );
    final uji = Uji(const [joko, agusFavorit]);
    await bukaAplikasi(tester, uji);
    await bukaTab(tester, 'Akun');
    await tekan(tester, find.text('Mitra Favorit'));
    // Derek tidak bisa dipesan langsung.
    expect(find.text('Agus Derek'), findsOneWidget);
    expect(find.text('Pesan Servis Berkala'), findsOneWidget);

    await tekan(tester, find.text('Pesan Servis Berkala'));
    await isiBooking(tester);
    expect(
      tester.getTopLeft(find.text('Bengkel Joko')).dy,
      lessThan(tester.getTopLeft(find.text('Budi Santoso')).dy),
      reason: 'Budi lebih dekat, tetapi Joko yang diminta',
    );
    expect(find.byTooltip('Hapus Bengkel Joko dari favorit'), findsOneWidget);

    // Hati yang ditekan di sini langsung terlihat saat kembali ke daftar.
    await tekan(tester, _simpanBudi);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Mitra Favorit'), findsOneWidget);
    expect(_hapusBudi, findsOneWidget);
  });

  dengan('mitra yang diminta tidak ada di sekitar: diberi tahu', (
    tester,
  ) async {
    final uji = Uji(const [budiFavorit]);
    uji.pesanan.mitraSekitar = [uji.pesanan.mitraSekitar.last];
    await bukaAplikasi(tester, uji);
    await bukaTab(tester, 'Akun');
    await tekan(tester, find.text('Mitra Favorit'));
    await tekan(tester, find.text('Pesan Servis Berkala'));
    await isiBooking(tester);
    expect(find.textContaining('Budi Santoso sedang tidak bisa'), findsOne);
    expect(find.text('Bengkel Joko'), findsOneWidget);
  });

  dengan('kosong, gagal memuat, dan mitra offline', (tester) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await bukaTab(tester, 'Akun');
    await tekan(tester, find.text('Mitra Favorit'));
    expect(find.text('Belum ada mitra favorit'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    uji.favorit.galat = Exception('x');
    await tekan(tester, find.text('Mitra Favorit'));
    expect(find.text('Coba Lagi'), findsOneWidget);

    uji.favorit
      ..galat = null
      ..kenal['m3'] = const MitraFavorit(
        id: 'm3',
        nama: 'Slamet',
        tipe: PartnerType.montir,
      )
      ..favorit.add('m3');
    await tekan(tester, find.text('Coba Lagi'));
    expect(find.text('Coba Lagi'), findsNothing);
    final tombol = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Sedang offline'),
    );
    expect(tombol.onPressed, isNull);
  });

  dengan('layar sempit dengan huruf besar tidak meluap', (tester) async {
    final uji = Uji(const [budiFavorit, agusFavorit]);
    uji.pesanan.pesanan['o1'] = _selesai();
    await bukaAplikasi(tester, uji, ukuran: const Size(360, 1500), skala: 1.3);
    await bukaTab(tester, 'Pesanan');
    await tekan(tester, find.text('Riwayat'));
    expect(_hapusBudi, findsOneWidget);
    await bukaTab(tester, 'Akun');
    await tekan(tester, find.text('Mitra Favorit'));
    await tekan(tester, find.text('Pesan Servis Berkala'));
    await isiBooking(tester);
    expect(_hapusBudi, findsOneWidget);
  });
}
