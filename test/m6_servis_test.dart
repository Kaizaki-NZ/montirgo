import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/format.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/profile.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/providers/servis_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class Uji {
  final pesanan = FakeOrderService();
  final kendaraan = FakeVehicleService();
  final notifikasi = FakeNotificationService();
  final chat = FakeChatService();
}

/// Selasa 22 Des 2026 pukul 09.30: jam 13, 15, 17 hari ini masih bisa dipesan.
final _sekarang = DateTime(2026, 12, 22, 9, 30);
final _besok10 = DateTime(2026, 12, 23, 10);

Future<void> bukaAplikasi(
  WidgetTester tester,
  Uji uji,
  Profile akun, {
  Size ukuran = const Size(411, 1400),
}) async {
  tester.view.devicePixelRatio = 2.625;
  tester.view.physicalSize = ukuran * 2.625;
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
        chat: uji.chat,
        pendaftaran: FakePendaftaranService(),
        dealer: FakeDealerService(),
        favorit: FakeFavoritService(),
        dataPribadi: FakeDataPribadiService(),
        notifikasi: uji.notifikasi,
      ),
      lokasi: FakeLocationService(IzinLokasi.diizinkan),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tekan(WidgetTester tester, String teks) =>
    tekanWidget(tester, find.text(teks));

Future<void> tekanWidget(WidgetTester tester, Finder tujuan) async {
  if (tujuan.evaluate().isEmpty) {
    await tester.dragUntilVisible(
      tujuan,
      find.byType(Scrollable).last,
      const Offset(0, -120),
    );
  }
  await tester.ensureVisible(tujuan.last);
  await tester.pumpAndSettle();
  await tester.tap(tujuan.last);
  await tester.pumpAndSettle();
}

/// Beranda → 45 → 40, lalu memilih Ganti oli besok jam 10.
Future<void> isiBooking(WidgetTester tester) async {
  await tekan(tester, 'Servis Berkala');
  await tekan(tester, 'Montir & Bengkel MontirGo');
  await tekan(tester, 'Ganti oli');
  await tekan(tester, 'Rab 23');
  await tekan(tester, '10.00');
}

void dengan(String nama, Future<void> Function(WidgetTester) isi) =>
    testWidgets(nama, (t) => withClock(Clock.fixed(_sekarang), () => isi(t)));

void main() {
  group('Pelanggan', () {
    dengan('booking sampai terkirim, lalu Lihat Pesanan', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Servis Berkala');
      expect(find.text('Mau diservis oleh siapa?'), findsOneWidget);
      expect(find.text('Paket mulai Rp60.000'), findsOneWidget);
      expect(find.text('Datang ke dealer atau servis ke rumah'), findsOneWidget);

      await tekan(tester, 'Montir & Bengkel MontirGo');
      FilledButton tombol() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Pilih Mitra'),
      );
      expect(tombol().onPressed, isNull); // paket & jadwal belum dipilih
      await tekan(tester, 'Ganti oli');
      expect(find.text('Rp70.000'), findsOneWidget); // 60.000 + 10.000
      expect(tombol().onPressed, isNull);
      await tekan(tester, 'Rab 23');
      await tekan(tester, '10.00');
      await tekan(tester, 'Pilih Mitra');

      expect(find.text('Ganti oli • Honda Beat'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Pilih').first);
      await tester.pumpAndSettle();
      expect(find.text('Kirim permintaan ke Budi Santoso?'), findsOneWidget);
      // Cara bayar wajib dipilih dulu.
      await tekan(tester, 'Kirim Permintaan');
      expect(uji.pesanan.servisDibuat, isEmpty); // belum dikirim
      await tekan(tester, 'Digital');
      await tekan(tester, 'Bayar & Kirim Permintaan');
      expect(uji.pesanan.pesanan.values.single.danaDitahan, 70000);

      final p = uji.pesanan.servisDibuat.single;
      expect(p.jadwal, _besok10);
      expect(p.mitra.id, budi.id);
      expect(p.kendaraan.id, 'v-beat');
      expect(p.estimasi, 70000);
      expect(find.text('Permintaan terkirim'), findsOneWidget);

      await tekan(tester, 'Lihat Pesanan');
      expect(find.text('Menunggu konfirmasi'), findsOneWidget);
      expect(find.text('Rab, 23 Des • 10.00'), findsOneWidget);
      expect(find.byTooltip('Telepon montir'), findsNothing);

      uji.pesanan.terimaOlehMitra(uji.pesanan.pesanan.keys.single);
      await tester.pumpAndSettle();
      expect(find.text('Servis terjadwal'), findsOneWidget);
      expect(find.byTooltip('Telepon montir'), findsOneWidget);
      expect(uji.notifikasi.tampil.last, contains('Terjadwal'));

      // Kembali → langsung Beranda dengan kartu Pesanan Aktif.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Butuh apa?'), findsOneWidget);
      expect(find.text('Terjadwal'), findsOneWidget);
    });

    dengan('tombol kembali tidak menghapus isian', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina);
      await isiBooking(tester);
      await tekan(tester, 'Pilih Mitra');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Rp70.000'), findsOneWidget);
      await tester.pageBack(); // ke layar 45
      await tester.pumpAndSettle();
      await tekan(tester, 'Montir & Bengkel MontirGo');
      expect(find.text('Rp70.000'), findsOneWidget);
      await tekan(tester, 'Pilih Mitra'); // jadwal juga masih terisi
      expect(find.textContaining('Rab, 23 Des • 10.00'), findsOneWidget);
    });

    dengan('urutan rating dan tidak ada mitra', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina);
      await isiBooking(tester);
      await tekan(tester, 'Pilih Mitra');
      double y(String nama) => tester.getTopLeft(find.text(nama)).dy;
      expect(y('Budi Santoso'), lessThan(y('Bengkel Joko')));
      await tekan(tester, 'Rating Tertinggi');
      expect(y('Bengkel Joko'), lessThan(y('Budi Santoso')));

      uji.pesanan.mitraSekitar = const [];
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tekan(tester, 'Pilih Mitra');
      expect(find.text('Belum ada mitra online di sekitarmu'), findsOneWidget);
    });

    dengan('ditolak → Pilih Mitra Lain: isian terisi, penolak hilang', (
      tester,
    ) async {
      final uji = Uji();
      final o = uji.pesanan.tambahServis(jadwal: _besok10);
      await bukaAplikasi(tester, uji, rina);
      await tester.tap(find.text('Lihat').first);
      await tester.pumpAndSettle();
      uji.pesanan.tolakOlehMitra(o.id, 'Jadwal saya sudah penuh');
      await tester.pumpAndSettle();
      expect(find.text('Budi Santoso tidak bisa mengerjakan'), findsOneWidget);
      expect(find.textContaining('Jadwal saya sudah penuh'), findsOneWidget);

      await tekan(tester, 'Pilih Mitra Lain');
      expect(find.text('Rp70.000'), findsOneWidget);
      await tekan(tester, 'Pilih Mitra');
      expect(find.text('Bengkel Joko'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsNothing);
    });

    dengan('jawaban mitra sampai walau pelanggan di Beranda', (tester) async {
      final uji = Uji();
      final o = uji.pesanan.tambahServis(jadwal: _besok10);
      await bukaAplikasi(tester, uji, rina);
      expect(find.text('Menunggu Konfirmasi'), findsOneWidget);
      expect(uji.notifikasi.tampil, isEmpty);

      uji.pesanan.terimaOlehMitra(o.id);
      await tester.pumpAndSettle();
      expect(find.text('Terjadwal'), findsOneWidget);
      expect(uji.notifikasi.tampil.single, contains('Rab, 23 Des • 10.00'));

      // Layar Pesanan dan Beranda sama-sama memantau: tetap satu notifikasi.
      await tester.tap(find.text('Lihat').first);
      await tester.pumpAndSettle();
      uji.pesanan.tolakOlehMitra(o.id, 'Motor saya mogok');
      await tester.pumpAndSettle();
      expect(uji.notifikasi.tampil, hasLength(2));
    });

    dengan('ditolak saat aplikasi tertutup tetap terlihat di Beranda', (
      tester,
    ) async {
      final uji = Uji();
      final o = uji.pesanan.tambahServis(jadwal: _besok10);
      uji.pesanan.tolakOlehMitra(o.id, 'Jadwal saya sudah penuh');
      await bukaAplikasi(tester, uji, rina);
      expect(find.text('Perlu tindakan: mitra tidak bisa'), findsOneWidget);

      // Kabar ini tidak menghalangi Darurat.
      await tekan(tester, 'Darurat');
      expect(find.text('Perlu tindakan: mitra tidak bisa'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tekan(tester, 'Lihat');
      expect(find.textContaining('Jadwal saya sudah penuh'), findsOneWidget);
      expect(find.text('Pilih Mitra Lain'), findsOneWidget);
      await tekan(tester, 'Kembali ke Beranda');
      expect(find.text('Perlu tindakan: mitra tidak bisa'), findsNothing);
    });

    dengan('kabar penolakan hilang bila sudah ada booking baru', (
      tester,
    ) async {
      final uji = Uji();
      final lama = uji.pesanan.tambahServis(jadwal: _besok10);
      uji.pesanan.tolakOlehMitra(lama.id, 'Jadwal saya sudah penuh');
      uji.pesanan.tambahServis(jadwal: _besok10);
      await bukaAplikasi(tester, uji, rina);
      expect(find.text('Perlu tindakan: mitra tidak bisa'), findsNothing);
      expect(find.text('Menunggu Konfirmasi'), findsOneWidget);
    });

    dengan('Darurat tetap bisa saat servis baru terjadwal', (tester) async {
      final uji = Uji();
      uji.pesanan.tambahServis(jadwal: _besok10);
      await bukaAplikasi(tester, uji, rina);
      expect(find.text('Menunggu Konfirmasi'), findsOneWidget);
      await tekan(tester, 'Darurat');
      expect(find.text('Panggil Montir Darurat'), findsOneWidget);
    });

    dengan('jatah gratis: Dealer Resmi tampil lebih dulu', (
      tester,
    ) async {
      final uji = Uji();
      uji.kendaraan.kendaraan = const [
        Vehicle(
          id: 'v-beat',
          type: VehicleType.motor,
          brand: 'Honda',
          model: 'Beat',
          plateNumber: 'AB 1234 XY',
          isPrimary: true,
          freeServiceTotal: 4,
          freeServiceUsed: 1,
        ),
      ];
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Servis Berkala');
      expect(find.text('Pakai jatah gratis'), findsOneWidget);
      expect(find.text('Jatah servis gratis: sisa 3 dari 4'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Dealer Resmi')).dy,
        lessThan(tester.getTopLeft(find.text('Montir & Bengkel MontirGo')).dy),
      );
    });

    dengan('garasi kosong: Tambah Kendaraan di tempat', (tester) async {
      final uji = Uji()..kendaraan.kendaraan = const [];
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Servis Berkala');
      await tekan(tester, 'Montir & Bengkel MontirGo');
      expect(find.text('Belum ada kendaraan'), findsOneWidget);
      expect(find.text('Pilih Paket'), findsNothing);
      await tekan(tester, 'Tambah Kendaraan');
      expect(find.text('Simpan Kendaraan'), findsOneWidget);
    });

    dengan('muat di HP kecil 360 dp dengan teks diperbesar', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina, ukuran: const Size(360, 640));
      await isiBooking(tester);
      await tekan(tester, 'Pilih Mitra');
      await tekanWidget(tester, find.widgetWithText(FilledButton, 'Pilih'));
      await tekan(tester, 'Tunai');
      await tekan(tester, 'Kirim Permintaan');
      await tekan(tester, 'Lihat Pesanan');
      expect(tester.takeException(), isNull);
      expect(find.text('Menunggu konfirmasi'), findsOneWidget);
    });
  });

  testWidgets('tidak dijawab 2 jam → batal otomatis, bisa pilih lagi', (
    tester,
  ) async {
    final uji = Uji();
    var sekarang = _sekarang;
    await withClock(Clock(() => sekarang), () async {
      uji.pesanan.tambahServis(jadwal: _besok10);
      await bukaAplikasi(tester, uji, rina);
      await tester.tap(find.text('Lihat').first);
      await tester.pumpAndSettle();
      expect(find.text('Menunggu konfirmasi'), findsOneWidget);
      sekarang = sekarang.add(const Duration(hours: 2, seconds: 1));
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.text('Budi Santoso belum menjawab'), findsOneWidget);
      expect(find.text('Pilih Mitra Lain'), findsOneWidget);
    });
  });

  group('Mitra', () {
    dengan('permintaan muncul walau offline; Terima → Jadwal Servis', (
      tester,
    ) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, budi);
      uji.pesanan.tambahServis(jadwal: _besok10);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Permintaan Servis Berkala'), findsOneWidget);
      expect(find.text('Ganti oli • Honda Beat'), findsOneWidget);
      expect(find.text('Rp63.000'), findsOneWidget); // 70.000 − 10%
      expect(find.text('Jawab sebelum 11.30'), findsOneWidget);
      expect(uji.notifikasi.tampil.single, contains('Permintaan'));

      await tekan(tester, 'Terima Jadwal');
      expect(find.text('Permintaan Servis Berkala'), findsNothing);
      expect(find.text('Jadwal Servis'), findsOneWidget);
      // Yang terjadwal bukan "Order Aktif": Beranda tetap bisa menerima lain.
      expect(find.text('Order Aktif'), findsNothing);
      expect(find.text('Kamu sedang offline'), findsOneWidget);

      await tester.tap(find.text('Rab, 23 Des • 10.00'));
      await tester.pumpAndSettle();
      expect(find.text('Jadwal: Rab, 23 Des • 10.00'), findsOneWidget);
      expect(find.text('Berangkat ke Lokasi'), findsOneWidget);
    });

    dengan('Tolak wajib alasan dan sampai ke pesanan', (tester) async {
      final uji = Uji()..pesanan.sebagaiMitra = true;
      final o = uji.pesanan.tambahServis(jadwal: _besok10);
      await bukaAplikasi(tester, uji, budi);
      await tekan(tester, 'Tolak');
      expect(uji.pesanan.pesanan[o.id]!.status, OrderStatus.searching);
      await tekan(tester, 'Lokasi terlalu jauh');
      await tekan(tester, 'Ya, Tolak');
      final hasil = uji.pesanan.pesanan[o.id]!;
      expect(hasil.cancelReason, CancelReason.partnerDeclined);
      expect(hasil.cancelNote, 'Lokasi terlalu jauh');
      expect(find.text('Permintaan Servis Berkala'), findsNothing);
    });

    dengan('jadwal dibatalkan pelanggan: hilang dan diberi tahu', (
      tester,
    ) async {
      final uji = Uji();
      final o = uji.pesanan.tambahServis(jadwal: _besok10);
      uji.pesanan.terimaOlehMitra(o.id);
      await bukaAplikasi(tester, uji, budi);
      expect(find.text('Jadwal Servis'), findsOneWidget);
      await uji.pesanan.batalkan(o.id, catatan: 'Jadwal saya berubah');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Jadwal Servis'), findsNothing);
      expect(uji.notifikasi.tampil.last, contains('dibatalkan pelanggan'));
    });

    dengan('Selesai: odometer wajib untuk Servis Berkala', (tester) async {
      final uji = Uji();
      final o = uji.pesanan.tambahServis(jadwal: _besok10);
      uji.pesanan.ubahOlehMitra(o.id, OrderStatus.inProgress);
      await bukaAplikasi(tester, uji, budi);
      await tekan(tester, 'Buka Order Aktif');
      await tekan(tester, 'Selesai');
      expect(find.text('Odometer (km)'), findsOneWidget);
      expect(find.text('Odometer (km), opsional'), findsNothing);
    });
  });

  group('ServisProvider', () {
    ServisProvider buat(Uji uji) => ServisProvider(
      katalog: FakeCatalogService(),
      kendaraan: uji.kendaraan,
      pesanan: uji.pesanan,
      lokasi: const LatLng(-7.796, 110.37),
    );

    test('jam minimal 2 jam lagi; hari tanpa jam kosong dilewati', () {
      withClock(Clock.fixed(_sekarang), () {
        final s = buat(Uji());
        expect(s.daftarTanggal.first, DateTime(2026, 12, 22));
        expect(s.daftarTanggal, hasLength(7));
        expect(s.jamTersedia(DateTime(2026, 12, 22)), [13, 15, 17]);
      });
      withClock(Clock.fixed(DateTime(2026, 12, 22, 15)), () {
        expect(buat(Uji()).jamTersedia(DateTime(2026, 12, 22)), [17]);
      });
      withClock(Clock.fixed(DateTime(2026, 12, 22, 15, 1)), () {
        final s = buat(Uji());
        expect(s.daftarTanggal.first, DateTime(2026, 12, 23));
        expect(s.daftarTanggal, hasLength(7));
      });
    });

    test(
      'jadwal kedaluwarsa saat form lama terbuka → tidak bisa dikirim',
      () async {
        var sekarang = _sekarang;
        await withClock(Clock(() => sekarang), () async {
          final uji = Uji();
          final s = buat(uji);
          await s.muat();
          s
            ..pilihPaket(s.daftarPaket.first)
            ..pilihTanggal(DateTime(2026, 12, 22))
            ..pilihJam(13);
          expect(s.siapPilihMitra, isTrue);
          sekarang = DateTime(2026, 12, 22, 11, 30);
          expect(s.siapPilihMitra, isFalse);
          expect(s.permintaan(uji.pesanan.mitraSekitar.first), isNull);
        });
      },
    );

    test('ganti jenis kendaraan: paket senama, harga jenis baru', () async {
      final uji = Uji();
      final s = buat(uji);
      await s.muat();
      s.pilihPaket(s.daftarPaket.first);
      expect(s.estimasi, 70000);
      await s.kendaraanDitambah(
        const Vehicle(
          id: 'v-avanza',
          type: VehicleType.mobil,
          brand: 'Toyota',
          model: 'Avanza',
          plateNumber: 'AB 5678 CD',
        ),
      );
      expect(s.paket?.id, 'p-oli-c');
      expect(s.estimasi, 160000);
    });
  });

  test('label status per layanan dan format jadwal', () {
    expect(
      OrderStatus.searching.labelUntuk(ServiceType.routine),
      'Menunggu Konfirmasi',
    );
    expect(OrderStatus.accepted.labelUntuk(ServiceType.routine), 'Terjadwal');
    expect(OrderStatus.accepted.labelUntuk(ServiceType.emergency), 'Diterima');
    expect(formatJadwal(_besok10), 'Rab, 23 Des • 10.00');
  });
}
