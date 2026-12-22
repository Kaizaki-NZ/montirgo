// Eskalasi ke derek: montir menyarankan (layar 19), pelanggan menjawab
// (layar 28), order montir ditutup dengan biaya cek.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/estimasi.dart';
import 'package:montirgo/core/teks_bayar.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/providers/order_aktif_mitra_provider.dart';
import 'package:montirgo/providers/pesanan_aktif_provider.dart';
import 'package:montirgo/screens/customer/pilih_lokasi_screen.dart';
import 'package:montirgo/services/location_service.dart';

import 'fakes.dart';
import 'm6_servis_test.dart' show Uji, bukaAplikasi, tekan;

const _bengkel = LatLng(-7.7750, 110.3750);
const _digital = PaymentMethod.digital;

/// Order Darurat Rp31.000 berjarak 1,6 km yang sedang dikerjakan Budi.
/// Biaya ceknya Rp25.000 + 2 × Rp3.000 = Rp31.000.
Order dikerjakan(
  FakeOrderService pesanan, {
  PaymentMethod metode = PaymentMethod.cash,
  int harga = 31000,
}) {
  final o = pesanan.tambahOrderTerbuka(
    metode: metode,
    jarakKm: 1.6,
    harga: harga,
  );
  pesanan.terimaOlehMitra(o.id);
  pesanan.ubahOlehMitra(o.id, OrderStatus.inProgress);
  return pesanan.pesanan[o.id]!;
}

Future<Order> sarankan(FakeOrderService pesanan, Order o) =>
    pesanan.sarankanDerek(
      o.id,
      alasan: 'Mesin rusak berat',
      tujuan: _bengkel,
      alamatTujuan: 'Bengkel Joko',
    );

Future<void> tunggu(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

OrderAktifMitraProvider buatMitra(
  FakeOrderService pesanan,
  Order o, [
  FakeNotificationService? notifikasi,
]) => OrderAktifMitraProvider(
  pesanan: pesanan,
  lokasi: FakeLocationService(IzinLokasi.diizinkan),
  notifikasi: notifikasi ?? FakeNotificationService(),
  order: o,
  partnerId: budi.id,
);

void main() {
  group('Hitungan & data', () {
    test('biaya cek sama dengan rumus database', () {
      expect(biayaCekMontir(1.6), 31000);
      expect(biayaCekMontir(2), 31000);
      expect(biayaCekMontir(null), 25000);
    });

    test('kolom database dibaca menjadi keadaan saran', () {
      Order baca(bool perlu, String? dijawab) => Order.fromMap({
        'id': 'x',
        'customer_id': 'c',
        'service_type': 'emergency',
        'package_id': 'p',
        'status': 'in_progress',
        'pickup_lat': -7.79,
        'pickup_lng': 110.37,
        'needs_towing': perlu,
        'towing_reason': 'Kecelakaan',
        'towing_lat': -7.76,
        'towing_lng': 110.38,
        'towing_answered_at': dijawab,
      });
      const jam = '2026-12-22T09:00:00Z';
      expect(baca(false, null).saranDerek, isNull);
      expect(baca(true, null).menungguJawabanDerek, isTrue);
      expect(baca(true, jam).derekDisetujui, isTrue);
      expect(baca(false, jam).derekDitolak, isTrue);
      final salinan = baca(true, null);
      expect(salinan.lengkapiDari(salinan).saranDerek?.alasan, 'Kecelakaan');
    });

    test('kalimat biaya cek: tunai, sisa kembali, dan kurang', () {
      final pesanan = FakeOrderService();
      expect(
        dikerjakan(pesanan).kalimatBiayaCek,
        'Bayar biaya cek Rp31.000 tunai ke montir.',
      );
      expect(
        dikerjakan(pesanan, metode: _digital, harga: 56000).kalimatBiayaCek,
        contains('sisanya Rp25.000 kembali'),
      );
      expect(
        dikerjakan(pesanan, metode: _digital, harga: 28000).kalimatBiayaCek,
        contains('kekurangan Rp3.000'),
      );
    });
  });

  group('Montir', () {
    test('sarankan, tunggu, disetujui, lalu tutup dengan biaya cek', () async {
      final pesanan = FakeOrderService();
      final notifikasi = FakeNotificationService();
      final o = dikerjakan(pesanan, metode: _digital, harga: 56000);
      final om = buatMitra(pesanan, o, notifikasi);
      expect(om.bisaSarankanDerek, isTrue);
      expect(
        await om.sarankanDerek(alasan: 'Kecelakaan', tujuan: _bengkel),
        isTrue,
      );
      expect(om.labelTombol, isNull); // tidak bisa ditutup dulu
      expect(om.bisaSarankanDerek, isFalse);

      await pesanan.jawabDerek(o.id, setuju: true);
      await Future<void>.delayed(Duration.zero);
      expect(om.order.derekDisetujui, isTrue);
      expect(om.labelTombol, 'Foto & Tutup Order');
      expect(om.order.estimasiPendapatanMitra, 27900);
      expect(notifikasi.tampil.single, contains('Pelanggan setuju diderek'));

      await om.selesai(foto: Uint8List.fromList([1]), hargaFinal: 99000);
      expect(om.order.finalPrice, 31000);
      expect(om.order.sudahDibayar, isTrue);
      expect(om.order.danaKembali, 25000);
      expect(om.order.hargaJauhDariEstimasi, isFalse);
      om.dispose();
    });

    test('ditolak: lanjut seperti biasa dan boleh menyarankan lagi', () async {
      final pesanan = FakeOrderService();
      final notifikasi = FakeNotificationService();
      final o = dikerjakan(pesanan);
      final om = buatMitra(pesanan, o, notifikasi);
      await om.sarankanDerek(alasan: 'Kecelakaan', tujuan: _bengkel);
      await pesanan.jawabDerek(o.id, setuju: false);
      await Future<void>.delayed(Duration.zero);
      expect(om.labelTombol, 'Selesai');
      expect(om.bisaSarankanDerek, isTrue);
      expect(om.order.estimasiPendapatanMitra, 27900);
      expect(notifikasi.tampil.single, contains('menolak derek'));
      om.dispose();
    });

    test('menarik saran tidak memunculkan notifikasi jawaban', () async {
      final pesanan = FakeOrderService()..sebagaiMitra = true;
      final notifikasi = FakeNotificationService();
      final om = buatMitra(pesanan, dikerjakan(pesanan), notifikasi);
      await om.sarankanDerek(alasan: 'Kecelakaan', tujuan: _bengkel);
      await om.tarikSaranDerek();
      await Future<void>.delayed(Duration.zero);
      expect(om.order.saranDerek, isNull);
      expect(om.labelTombol, 'Selesai');
      expect(notifikasi.tampil, isEmpty);
      om.dispose();
    });

    testWidgets('sheet Butuh Derek sampai form tutup order', (tester) async {
      final uji = Uji();
      final o = dikerjakan(uji.pesanan);
      await bukaAplikasi(tester, uji, budiOnline);
      await tekan(tester, 'Buka Order Aktif');
      await tekan(tester, 'Butuh derek?');
      final tombol = find.widgetWithText(FilledButton, 'Sarankan ke Pelanggan');
      expect(tester.widget<FilledButton>(tombol).onPressed, isNull);
      await tekan(tester, 'Mesin rusak berat');
      await tekan(tester, 'Pilih bengkel tujuan di peta');
      // Menggeser peta tidak stabil di tes, jadi hasilnya dikirim langsung.
      Navigator.of(tester.element(find.byType(PilihLokasiScreen)))
          .pop(const LokasiTerpilih(_bengkel, 'Bengkel Joko'));
      await tester.pumpAndSettle();
      expect(find.text('Bengkel Joko'), findsOneWidget);
      expect(find.text('Rp27.900'), findsWidgets);
      expect(find.text('Estimasi derek'), findsOneWidget);
      await tekan(tester, 'Sarankan ke Pelanggan');
      expect(find.text('Menunggu persetujuan pelanggan'), findsOneWidget);
      expect(find.text('Tarik Saran Derek'), findsOneWidget);
      expect(find.text('Selesai'), findsNothing);

      await uji.pesanan.jawabDerek(o.id, setuju: true);
      await tester.pumpAndSettle();
      await tekan(tester, 'Foto & Tutup Order');
      expect(find.text('Biaya cek (tetap)'), findsOneWidget);
      expect(find.text('Harga final (Rp)'), findsNothing);
      expect(find.text('Foto Kondisi Kendaraan'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('sheet montir & layar terima kasih muat di HP kecil', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const kecil = Size(360, 640);
    final uji = Uji();
    final o = dikerjakan(uji.pesanan);
    await bukaAplikasi(tester, uji, budiOnline, ukuran: kecil);
    await tekan(tester, 'Buka Order Aktif');
    await tekan(tester, 'Butuh derek?');
    expect(find.text('Tujuan Derek'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());

    await sarankan(uji.pesanan, o);
    await uji.pesanan.jawabDerek(o.id, setuju: true);
    final selesai = await uji.pesanan.ubahStatus(o.id, OrderStatus.completed);
    uji.pesanan.riwayat = selesai;
    await bukaAplikasi(tester, uji, rina, ukuran: kecil);
    await tekan(tester, 'Nilai');
    expect(find.text('Pengecekan selesai'), findsOneWidget);
    await tekan(tester, 'Ketuk bintang untuk menilai');
    await tester.tap(find.byTooltip('5 bintang'));
    await tester.pump();
    await tester.tap(find.text('Kirim Ulasan'));
    await tester.pumpAndSettle();
    expect(find.text('Terima kasih!'), findsOneWidget);
    expect(find.text('Pesan Derek'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('ganti akun di HP yang sama: kabar akun lama tidak muncul', () async {
    final pesanan = FakeOrderService();
    final notifikasi = FakeNotificationService();
    final o = dikerjakan(pesanan);
    final aktif = PesananAktifProvider(pesanan, notifikasi)..gantiAkun(rina.id);
    await aktif.muat();
    expect(aktif.order?.id, o.id);
    aktif.gantiAkun(budi.id);
    expect(aktif.order, isNull);
    await sarankan(pesanan, o);
    await Future<void>.delayed(Duration.zero);
    expect(notifikasi.tampil, isEmpty);

    // Keluar selagi memuat: hasilnya tidak dipasang ke akun berikutnya.
    aktif.gantiAkun(rina.id);
    final memuat = aktif.muat();
    aktif.gantiAkun(null);
    await memuat;
    expect(aktif.order, isNull);
    aktif.dispose();
  });

  group('Pelanggan', () {
    testWidgets('diberi tahu, setuju, lalu derek dipesan dari saran', (
      tester,
    ) async {
      final uji = Uji();
      final o = dikerjakan(uji.pesanan);
      await bukaAplikasi(tester, uji, rina);
      await sarankan(uji.pesanan, o);
      await tester.pumpAndSettle();
      expect(uji.notifikasi.tampil.single, contains('menyarankan derek'));
      expect(find.text('Montir menyarankan derek'), findsOneWidget);

      await tekan(tester, 'Lihat');
      expect(find.text('Saran Derek'), findsOneWidget);
      expect(find.text('Mesin rusak berat'), findsOneWidget);
      expect(find.text('Rp31.000'), findsOneWidget);
      final estimasi = EstimasiDerek.antara(
        o.titikJemput,
        _bengkel,
        tarifDasar: 150000,
        tarifPerKm: 15000,
      ).total;
      expect(estimasi, greaterThan(150000));

      await tekan(tester, 'Setuju, Pesan Derek');
      expect(uji.pesanan.pesanan[o.id]!.derekDisetujui, isTrue);
      expect(find.text('Bengkel Joko'), findsOneWidget);
      expect(find.textContaining('dari saran montir'), findsOneWidget);

      // Montir menutup ordernya: form derek tidak terganti layar lain.
      await uji.pesanan.ubahStatus(o.id, OrderStatus.completed);
      await tester.pumpAndSettle();
      expect(find.text('Pesan Derek Sekarang'), findsOneWidget);

      await tekan(tester, 'Pesan Derek Sekarang');
      await tekan(tester, 'Tunai');
      await tester.tap(find.widgetWithText(FilledButton, 'Pesan Derek'));
      await tunggu(tester);
      final p = uji.pesanan.derekDibuat.single;
      expect(p.asalOrderId, o.id);
      expect(p.tujuan, _bengkel);
      expect(p.estimasi.total, estimasi);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('menolak: kembali ke Lacak tanpa notifikasi baru', (
      tester,
    ) async {
      final uji = Uji();
      final o = dikerjakan(uji.pesanan);
      await sarankan(uji.pesanan, o);
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Lihat');
      await tekan(tester, 'Tolak, Lanjut Diperbaiki di Tempat');
      expect(find.text('Montir sedang mengerjakan'), findsOneWidget);
      expect(find.textContaining('memilih tanpa derek'), findsOneWidget);
      expect(uji.notifikasi.tampil, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('setuju lalu keluar: derek masih bisa dipesan, sekali saja', (
      tester,
    ) async {
      final uji = Uji();
      final o = dikerjakan(uji.pesanan);
      await sarankan(uji.pesanan, o);
      await uji.pesanan.jawabDerek(o.id, setuju: true);
      await bukaAplikasi(tester, uji, rina);
      expect(find.text('Kamu setuju diderek'), findsOneWidget);
      await tekan(tester, 'Lihat');
      expect(find.text('Kamu setuju diderek'), findsOneWidget);
      expect(find.text('Pesan Derek'), findsOneWidget);

      await uji.pesanan.ubahStatus(o.id, OrderStatus.completed);
      uji.pesanan.tambahDerek(asalOrderId: o.id);
      await tester.pumpAndSettle();
      expect(find.text('Pengecekan selesai'), findsOneWidget);
      expect(find.text('Biaya cek montir'), findsOneWidget);
      expect(find.text('Lihat Pesanan Derek'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('layar saran muat di HP kecil dengan teks diperbesar', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final uji = Uji();
      final o = dikerjakan(uji.pesanan, metode: _digital, harga: 56000);
      await sarankan(uji.pesanan, o);
      await bukaAplikasi(tester, uji, rina, ukuran: const Size(360, 640));
      await tekan(tester, 'Lihat');
      expect(find.text('Saran Derek'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
