// Bayar di awal: metode dipilih saat memesan, dana digital ditahan, lalu
// diteruskan ke mitra saat ia menekan Selesaikan.
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/teks_bayar.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/pendapatan.dart';
import 'package:montirgo/providers/pesanan_aktif_provider.dart';

import 'fakes.dart';
import 'm6_servis_test.dart' show Uji, bukaAplikasi, tekan;

const _digital = PaymentMethod.digital;

/// Order Darurat estimasi Rp31.000 yang sudah selesai dengan [harga].
Future<Order> selesai(
  FakeOrderService pesanan,
  int harga, {
  PaymentMethod metode = _digital,
}) async {
  final o = pesanan.tambahOrderTerbuka(metode: metode);
  pesanan.terimaOlehMitra(o.id);
  return pesanan.ubahStatus(o.id, OrderStatus.completed, hargaFinal: harga);
}

Future<void> tunggu(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  group('Uang di Order', () {
    test('kolom database terbaca dan ikut tersalin', () {
      final o = Order.fromMap(const {
        'id': 'x',
        'customer_id': 'c',
        'service_type': 'emergency',
        'package_id': 'p',
        'status': 'completed',
        'pickup_lat': -7.79,
        'pickup_lng': 110.37,
        'final_price': 40000,
        'payment_method': 'digital',
        'payment_status': 'held',
        'held_amount': 31000,
      });
      final salinan = o.lengkapiDari(o);
      expect(salinan.paymentMethod, _digital);
      expect(salinan.statusBayar, StatusBayar.held);
      expect(salinan.kekurangan, 9000);
      expect(salinan.perluBayar, isTrue);
      expect(salinan.danaKembali, 0);
    });

    test('pesanan lama tanpa metode tidak disuruh menyiapkan tunai', () {
      final o = Order.fromMap(const {
        'id': 'x',
        'customer_id': 'c',
        'service_type': 'emergency',
        'package_id': 'p',
        'status': 'in_progress',
        'pickup_lat': -7.79,
        'pickup_lng': 110.37,
        'payment_status': 'unpaid',
      });
      expect(o.kalimatBayarBerjalan, 'Cara bayar dipilih setelah selesai.');
    });

    test('selesai sesuai estimasi: lunas tanpa sisa', () async {
      final o = await selesai(FakeOrderService(), 31000);
      expect(o.sudahDibayar, isTrue);
      expect(o.danaKembali, 0);
      expect(o.kalimatHasilMitra, contains('sudah masuk'));
    });

    test('selesai lebih murah: sisa dikembalikan', () async {
      final o = await selesai(FakeOrderService(), 25000);
      expect(o.sudahDibayar, isTrue);
      expect(o.danaKembali, 6000);
    });

    test('batal: seluruh dana dikembalikan', () async {
      final pesanan = FakeOrderService();
      final o = pesanan.tambahOrderTerbuka(metode: _digital);
      expect(o.statusBayar, StatusBayar.held);
      final batal = await pesanan.batalkan(o.id, catatan: 'Lainnya');
      expect(batal.statusBayar, StatusBayar.refunded);
      expect(batal.danaKembali, 31000);
      expect(batal.kalimatBatal, 'Dana digital Rp31.000 dikembalikan penuh.');
    });

    test('Tunai tidak pernah menahan dana', () async {
      final o = await selesai(
        FakeOrderService(),
        40000,
        metode: PaymentMethod.cash,
      );
      expect(o.sudahDibayar, isTrue);
      expect(o.kekurangan, 0);
      expect(o.kalimatHasilMitra, contains('tunai Rp40.000'));
    });

    test('pendapatan yang menunggu kekurangan belum dihitung', () async {
      final pesanan = FakeOrderService();
      Map<String, dynamic> baris(String status) => {
        'id': status,
        'customer_id': 'c',
        'service_type': 'emergency',
        'package_id': 'p',
        'status': 'completed',
        'pickup_lat': -7.79,
        'pickup_lng': 110.37,
        'final_price': 40000,
        'partner_earning': 36000,
        'payment_method': 'digital',
        'payment_status': status,
        'held_amount': 31000,
        'completed_at': DateTime.now().toUtc().toIso8601String(),
      };
      expect(pesanan.pesanan, isEmpty);
      final r = RingkasanPendapatan.dari([
        Order.fromMap(baris('held')),
        Order.fromMap(baris('paid')),
      ], DateTime.now());
      expect(r.hariIni, 36000);
    });
  });

  test(
    'Beranda mengajak memberi ulasan, tanpa menghalangi pesanan baru',
    () async {
      final pesanan = FakeOrderService();
      pesanan.riwayat = await selesai(pesanan, 31000);
      final aktif = PesananAktifProvider(pesanan, FakeNotificationService());
      await aktif.muat();
      expect(aktif.order?.id, pesanan.riwayat!.id);
      expect(aktif.penghalang, isNull);

      // Lewat sehari tidak ditawarkan lagi.
      await withClock(
        Clock.fixed(DateTime.now().add(const Duration(days: 2))),
        () async {
          final besok = PesananAktifProvider(
            pesanan,
            FakeNotificationService(),
          );
          await besok.muat();
          expect(besok.order, isNull);
        },
      );
    },
  );

  group('Pelanggan', () {
    testWidgets('Darurat digital: pilih, dana ditahan, batal, dana kembali', (
      tester,
    ) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Darurat');
      await tekan(tester, 'Ban bocor');
      await tekan(tester, 'Cari Montir Terdekat');
      expect(find.text('Mau bayar pakai apa?'), findsOneWidget);

      // Belum memilih: tombol mati dan pesanan belum dibuat.
      await tester.tap(find.text('Cari Montir'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(uji.pesanan.pesanan, isEmpty);

      await tekan(tester, 'Digital');
      await tester.tap(find.text('Bayar & Cari Montir'));
      await tunggu(tester);
      await tunggu(tester);
      final o = uji.pesanan.pesanan.values.single;
      expect(o.paymentMethod, _digital);
      expect(o.danaDitahan, 31000);
      expect(find.textContaining('Rp31.000 ditahan dulu'), findsOneWidget);

      await tester.tap(find.text('Batalkan Pencarian'));
      await tunggu(tester);
      expect(find.textContaining('dikembalikan penuh'), findsOneWidget);
      await tester.tap(find.text('Masalah sudah teratasi'));
      await tester.pump();
      await tester.tap(find.text('Ya, Batalkan'));
      await tunggu(tester);
      expect(find.text('Pesanan dibatalkan'), findsOneWidget);
      expect(find.textContaining('dikembalikan penuh'), findsWidgets);
    });

    testWidgets('menutup pilihan bayar tidak membuat pesanan', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, rina);
      await tekan(tester, 'Darurat');
      await tekan(tester, 'Ban bocor');
      await tekan(tester, 'Cari Montir Terdekat');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(find.text('Mau bayar pakai apa?'), findsNothing);
      expect(find.text('Cari Montir Terdekat'), findsOneWidget);
      expect(uji.pesanan.pesanan, isEmpty);
    });

    testWidgets('pilihan bayar muat di HP kecil dengan teks diperbesar', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await bukaAplikasi(tester, Uji(), rina, ukuran: const Size(360, 640));
      await tekan(tester, 'Darurat');
      await tekan(tester, 'Ban bocor');
      await tekan(tester, 'Cari Montir Terdekat');
      expect(find.text('Mau bayar pakai apa?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('harga final lebih besar: bayar kekurangannya saja', (
      tester,
    ) async {
      final uji = Uji();
      final o = await selesai(uji.pesanan, 40000);
      await bukaAplikasi(tester, uji, rina);
      expect(find.text('Selesai, ada kekurangan'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Bayar'));
      await tester.pumpAndSettle();
      expect(find.text('Kekurangan yang dibayar'), findsOneWidget);
      expect(find.text('Rp9.000'), findsOneWidget);
      expect(find.text('Tunai'), findsNothing); // metode tidak ditanya lagi

      await tekan(tester, 'Ketuk bintang untuk menilai');
      await tester.tap(find.byTooltip('5 bintang'));
      await tester.pump();
      await tester.tap(find.text('Bayar & Kirim Ulasan'));
      await tester.pumpAndSettle();
      expect(find.text('Terima kasih!'), findsOneWidget);
      expect(uji.pesanan.pesanan[o.id]!.sudahDibayar, isTrue);
      expect(uji.pesanan.pesanan[o.id]!.paymentMethod, _digital);
    });
  });

  testWidgets('mitra melihat cara bayar di kartu order masuk', (tester) async {
    final uji = Uji();
    await bukaAplikasi(tester, uji, agus);
    uji.pesanan.tambahDerek(metode: _digital);
    await tunggu(tester);
    await tunggu(tester);
    expect(
      find.text('Digital: dana pelanggan sudah ditahan aplikasi.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  test('form selesai mitra: tunai, cukup, dan kurang', () {
    final pesanan = FakeOrderService();
    final tunai = pesanan.tambahOrderTerbuka();
    final digital = pesanan.tambahOrderTerbuka(metode: _digital);
    expect(tunai.kalimatSelesaiMitra(35000), contains('tunai Rp35.000'));
    expect(digital.kalimatSelesaiMitra(31000), contains('begitu order'));
    expect(digital.kalimatSelesaiMitra(40000), contains('kekurangan Rp9.000'));
  });
}
