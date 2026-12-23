import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/qr_kecil.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/dealer.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/chip_pilihan.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:montirgo/widgets/qr_booking.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _beat = Vehicle(
  id: 'v-beat',
  type: VehicleType.motor,
  brand: 'Honda',
  model: 'Beat',
  plateNumber: 'AB 1234 XY',
  isPrimary: true,
  freeServiceTotal: 4,
  freeServiceUsed: 1,
  freeServiceMaxKm: 4000,
);

class Uji {
  final pesanan = FakeOrderService();
  final kendaraan = FakeVehicleService()..kendaraan = const [_beat];
  late final dealer = FakeDealerService(kendaraan);
}

/// Selasa 22 Des 2026 pukul 09.30 WIB, apa pun zona waktu komputer tes.
final _sekarang = DateTime.utc(2026, 12, 22, 2, 30);

/// Jam WIB pada tanggal di bulan Desember 2026.
DateTime _wib(int tanggal, int jam) =>
    FakeDealerService.jamWib(DateTime(2026, 12, tanggal), jam);

Future<void> bukaAplikasi(
  WidgetTester tester,
  Uji uji, {
  Size ukuran = const Size(411, 1500),
}) async {
  tester.view.devicePixelRatio = 2.625;
  tester.view.physicalSize = ukuran * 2.625;
  addTearDown(tester.view.reset);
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

Future<void> pilihDealer(WidgetTester tester) async {
  await tekan(tester, 'Servis Berkala');
  await tekan(tester, 'Dealer Resmi');
  await tekanWidget(tester, find.widgetWithText(FilledButton, 'Pilih').first);
}

/// Beranda → 45 → 42 → 43 → 44 dengan jatah gratis, besok jam 09.00.
Future<void> buatBooking(WidgetTester tester) async {
  await pilihDealer(tester);
  await tekan(tester, '09.00');
  await tekan(tester, 'Booking Sekarang');
}

void dengan(String nama, Future<void> Function(WidgetTester) isi) =>
    testWidgets(nama, (t) => withClock(Clock.fixed(_sekarang), () => isi(t)));

void main() {
  group('QR booking', () {
    test('matriksnya sama dengan yang sudah terbaca pemindai', () {
      // Hasil ini dibaca balik dengan benar oleh pembaca QR OpenCV.
      const harapan = [
        '111111100111001111111',
        '100000101100001000001',
        '101110100101101011101',
        '101110100011001011101',
        '101110101001101011101',
        '100000100111001000001',
        '111111101010101111111',
        '000000000000000000000',
        '101010100110100010010',
        '001110001111000001111',
        '001010110101010011110',
        '110101011001110000100',
        '011001110101000111111',
        '000000001110010011011',
        '111111100110110010100',
        '100000100000011011011',
        '101110101100101101111',
        '101110100111010011110',
        '101110101111001110101',
        '100000100101110001011',
        '111111101011001010101',
      ];
      final baris = [
        for (final b in buatQrKecil('DLR-2612-0457'))
          b.map((gelap) => gelap ? '1' : '0').join(),
      ];
      expect(baris, harapan);
    });

    test('teks yang tidak muat ditolak', () {
      expect(() => buatQrKecil('huruf kecil'), throwsArgumentError);
      expect(() => buatQrKecil('A' * 21), throwsArgumentError);
      expect(() => buatQrKecil(''), throwsArgumentError);
    });
  });

  test('jam dealer selalu WIB', () {
    expect(keWib(DateTime.utc(2026, 12, 22, 18)), DateTime(2026, 12, 23, 1));
  });

  dengan('booking jatah gratis sampai tiket, lalu Lihat Pesanan', (
    tester,
  ) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await tekan(tester, 'Servis Berkala');
    await tekan(tester, 'Dealer Resmi');
    expect(find.text('Servis di Dealer Resmi'), findsOneWidget);
    expect(find.textContaining('servis ke-2 dari 4'), findsOneWidget);
    expect(find.text('Slot terdekat: Besok 09.00'), findsNWidgets(2));
    expect(
      find.text('Nama dealer adalah contoh untuk simulasi.'),
      findsOneWidget,
    );

    await tekan(tester, 'Pilih');
    // Tombol "Pilih" terakhir = dealer kedua, yang tidak melayani ke rumah.
    expect(find.text('AHAZZ Kaliurang'), findsOneWidget);
    expect(find.text('Servis ke Rumah'), findsNothing);
    await tekan(tester, 'Ganti');
    await tester.tap(find.widgetWithText(FilledButton, 'Pilih').first);
    await tester.pumpAndSettle();

    // Hari sudah mengikuti slot terdekat; jam belum dipilih.
    expect(find.text('Pilih Jam Dulu'), findsOneWidget);
    expect(find.text('Servis Berkala ke-2 (Gratis Jasa)'), findsOneWidget);
    expect(find.text('Rp45.000'), findsNWidgets(2)); // suku cadang & total
    await tekan(tester, '09.00');
    await tester.enterText(find.byType(TextField), 'Rem bunyi');
    await tekan(tester, 'Booking Sekarang');

    final p = uji.dealer.permintaan.single;
    expect(p.jadwal, _wib(23, 9));
    expect(p.gratis, isTrue);
    expect(p.mode, ModeDealer.diDealer);
    expect(p.catatan, 'Rem bunyi');
    expect(find.text('Booking dikonfirmasi'), findsOneWidget);
    expect(find.text('DLR-2612-0457'), findsOneWidget);
    expect(find.byType(QrBooking), findsOneWidget);
    expect(find.text('Rab, 23 Des • 09.00 WIB'), findsOneWidget);
    expect(find.text('Buka Peta'), findsOneWidget);

    await tekan(tester, 'Lihat Pesanan');
    expect(find.text('Dealer Resmi'), findsOneWidget);
    expect(find.text('Servis Berkala • Honda Beat'), findsOneWidget);
    expect(find.text('Dikonfirmasi'), findsOneWidget);
  });

  dengan('servis ke rumah reguler: biaya kunjungan dan lokasi', (tester) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await tekan(tester, 'Servis Berkala');
    await tekan(tester, 'Dealer Resmi');
    await tekanWidget(
      tester,
      find.widgetWithText(ChipPilihan, 'Servis ke Rumah'),
    );
    expect(find.text('AHAZZ Kaliurang'), findsNothing);
    await tekan(tester, 'Pilih');
    expect(find.text('Lokasi Kunjungan'), findsOneWidget); // ikut saringan
    await tekan(tester, 'Servis Berkala Reguler');
    expect(find.text('Rp145.000'), findsOneWidget); // 75 + 25 + 45 ribu
    await tekan(tester, '10.00');
    await tekan(tester, 'Booking Sekarang');
    expect(uji.dealer.permintaan.single.mode, ModeDealer.keRumah);
    expect(uji.dealer.permintaan.single.gratis, isFalse);
    expect(find.text('Lokasi kunjungan'), findsOneWidget);
    expect(find.text('Buka Peta'), findsNothing);
  });

  dengan('jam penuh tidak bisa dipilih', (tester) async {
    final uji = Uji()..dealer.jamPenuh = {15};
    await bukaAplikasi(tester, uji);
    await pilihDealer(tester);
    expect(find.text('15.00 • Penuh'), findsOneWidget);
    await tekan(tester, '15.00 • Penuh');
    expect(find.text('Pilih Jam Dulu'), findsOneWidget);
  });

  dengan('slot keburu diambil orang lain: pesan jelas, isian tetap', (
    tester,
  ) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await pilihDealer(tester);
    await tester.enterText(find.byType(TextField), 'Rem bunyi');
    await tekan(tester, '09.00');
    uji.dealer.jamPenuh = {9};
    await tekan(tester, 'Booking Sekarang');
    expect(
      find.text('Jam itu baru saja penuh. Pilih jam lain.'),
      findsOneWidget,
    );
    expect(find.text('09.00 • Penuh'), findsOneWidget);
    expect(find.text('Rem bunyi'), findsOneWidget);
    expect(find.text('Pilih Jam Dulu'), findsOneWidget);
  });

  dengan('simulasi sampai selesai: odometer wajib, jatah berkurang', (
    tester,
  ) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await buatBooking(tester);
    await tekan(tester, 'Simulasi: lanjutkan status');
    expect(find.text('Kendaraan diterima'), findsOneWidget);
    expect(find.text('Batalkan Booking'), findsNothing);
    expect(find.text('Ubah Jadwal'), findsNothing);
    await tekan(tester, 'Simulasi: lanjutkan status');
    expect(find.text('Sedang dikerjakan'), findsOneWidget);
    await tekan(tester, 'Simulasi: lanjutkan status');
    await tekan(tester, 'Simpan'); // belum diisi: tidak terjadi apa-apa
    expect(uji.dealer.booking.single.status, StatusDealer.dikerjakan);
    await tester.enterText(find.byType(TextField), '3900');
    await tester.pump();
    await tekan(tester, 'Simpan');
    expect(find.text('Servis selesai'), findsOneWidget);
    expect(find.textContaining('3.900 km'), findsOneWidget);
    expect(find.text('Simulasi: lanjutkan status'), findsNothing);
    expect(find.byType(QrBooking), findsNothing);

    await tekan(tester, 'Kembali ke Beranda');
    expect(find.text('Lihat Tiket'), findsNothing);
    await tekan(tester, 'Garasi');
    expect(find.text('Servis gratis: sisa 2'), findsOneWidget);
    expect(find.text('Servis terakhir: 3.900 km'), findsOneWidget);
    await tekan(tester, 'Pesanan');
    await tekan(tester, 'Riwayat');
    expect(find.text('Selesai'), findsOneWidget);
    expect(find.text('Lihat Tiket'), findsOneWidget);
  });

  dengan('kartu Beranda: ubah jadwal lalu batalkan', (tester) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await buatBooking(tester);
    await tekan(tester, 'Kembali ke Beranda');
    expect(
      find.text('AHAZZ Sinar Jaya Motor\nRab, 23 Des • 09.00 WIB'),
      findsOneWidget,
    );
    await tekan(tester, 'Lihat Tiket');
    expect(find.text('Lihat Pesanan'), findsNothing); // bukan booking baru

    await tekan(tester, 'Ubah Jadwal');
    expect(
      find.text('Jadwal sekarang: Rab, 23 Des • 09.00 WIB'),
      findsOneWidget,
    );
    expect(find.text('09.00 • Jadwalmu'), findsOneWidget);
    await tekan(tester, 'Kam 24');
    await tekan(tester, '14.00');
    await tekan(tester, 'Simpan Jadwal');
    expect(find.text('Kam, 24 Des • 14.00 WIB'), findsOneWidget);
    expect(uji.dealer.booking.single.jadwal, _wib(24, 14));

    await tekan(tester, 'Batalkan Booking');
    await tekan(tester, 'Jadwal saya berubah');
    await tekan(tester, 'Ya, Batalkan');
    expect(find.text('Booking dibatalkan'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Lihat Tiket'), findsNothing);
  });

  dengan('kendaraan yang sudah dibooking membuka tiketnya', (tester) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji);
    await buatBooking(tester);
    await tekan(tester, 'Kembali ke Beranda');
    await tekan(tester, 'Servis Berkala');
    expect(find.text('Sudah ada booking'), findsOneWidget);
    await tekan(tester, 'Dealer Resmi');
    expect(find.text('DLR-2612-0457'), findsOneWidget);
  });

  group('batas km jatah gratis', () {
    Vehicle beat(int? km, {int? batas = 4000}) => Vehicle(
      id: 'v',
      type: VehicleType.motor,
      brand: 'Honda',
      model: 'Beat',
      plateNumber: 'AB 1 X',
      freeServiceTotal: 4,
      freeServiceUsed: 1,
      freeServiceMaxKm: batas,
      odometerTerakhir: km,
    );

    test('tepat di batas masih boleh, lewat satu km tidak', () {
      expect(beat(4000).bisaServisGratis, isTrue);
      expect(beat(4001).bisaServisGratis, isFalse);
      expect(beat(4001).jatahLewatBatasKm, isTrue);
    });

    test('tanpa batas atau tanpa catatan odometer tetap berlaku', () {
      expect(beat(90000, batas: null).bisaServisGratis, isTrue);
      expect(beat(null).bisaServisGratis, isTrue);
    });

    dengan('lewat batas: dijelaskan, hanya paket Reguler', (tester) async {
      final uji = Uji()..kendaraan.odometer = {'v-beat': 12600};
      await bukaAplikasi(tester, uji);
      await tekan(tester, 'Garasi');
      expect(find.text('Servis gratis: lewat batas km'), findsOneWidget);
      await tekan(tester, 'Beranda');
      await tekan(tester, 'Servis Berkala');
      expect(find.text('Pakai jatah gratis'), findsNothing);
      await tekan(tester, 'Dealer Resmi');
      expect(
        find.textContaining('Batasnya 4.000 km, sedangkan servis terakhir'),
        findsOneWidget,
      );
      await tekanWidget(
        tester,
        find.widgetWithText(FilledButton, 'Pilih').first,
      );
      expect(find.textContaining('(Gratis Jasa)'), findsNothing);
      await tekan(tester, '09.00');
      await tekan(tester, 'Booking Sekarang');
      expect(uji.dealer.permintaan.single.gratis, isFalse);
    });
  });

  dengan('merek tanpa dealer: diarahkan ke cara lain', (tester) async {
    final uji = Uji()..dealer.dealer = const [];
    await bukaAplikasi(tester, uji);
    await tekan(tester, 'Servis Berkala');
    await tekan(tester, 'Dealer Resmi');
    expect(find.text('Belum ada dealer Honda'), findsOneWidget);
    await tekan(tester, 'Pilih Cara Lain');
    expect(find.text('Mau diservis oleh siapa?'), findsOneWidget);
  });

  dengan('layar kecil dengan teks HP besar tidak meluap', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final uji = Uji()..dealer.jamPenuh = {8};
    await bukaAplikasi(tester, uji, ukuran: const Size(360, 640));
    await buatBooking(tester);
    expect(find.text('Booking dikonfirmasi'), findsOneWidget);
    await tekan(tester, 'Ubah Jadwal');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tekan(tester, 'Lihat Pesanan');
    expect(find.text('Lihat Tiket'), findsOneWidget);
  });
}
