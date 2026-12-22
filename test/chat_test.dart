// Chat per order (layar 13): pelanggan ↔ mitra, angka belum dibaca,
// notifikasi, kirim ulang, dan chat yang ditutup setelah order berakhir.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/pesan.dart';
import 'package:montirgo/providers/chat_provider.dart';
import 'package:montirgo/providers/kabar_chat_provider.dart';
import 'package:montirgo/screens/shared/chat_screen.dart';

import 'fakes.dart';
import 'eskalasi_derek_test.dart' show dikerjakan, tunggu;
import 'm6_servis_test.dart' show Uji, bukaAplikasi, tekan, tekanWidget;

Future<void> jeda() => Future<void>.delayed(Duration.zero);

Future<void> _ketuk(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tunggu(tester);
}

/// Membuka chat sebagai Rina dari layar Lacak.
Future<(Uji, Order)> bukaChatPelanggan(
  WidgetTester tester, {
  Size ukuran = const Size(411, 900),
}) async {
  final uji = Uji()..chat.pemakai = rina.id;
  final o = dikerjakan(uji.pesanan);
  await bukaAplikasi(tester, uji, rina, ukuran: ukuran);
  await tekan(tester, 'Lacak');
  await tekanWidget(tester, find.byTooltip('Chat montir'));
  return (uji, o);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('baris database dibaca menjadi pesan', () {
    final p = Pesan.fromMap({
      'id': 'm',
      'order_id': 'o',
      'partner_id': 'b',
      'sender_id': 'r',
      'body': null,
      'photo_path': 'o/chat-m.jpg',
      'created_at': '2026-12-22T09:00:00Z',
      'read_at': '2026-12-22T09:01:00Z',
      'pengirim': {'full_name': 'Rina Wulandari'},
    });
    expect(p.dibaca, isTrue);
    expect(p.adaFoto, isTrue);
    expect(p.ringkas, 'Mengirim foto');
    expect(p.namaPengirim, 'Rina Wulandari');
  });

  group('KabarChatProvider', () {
    test('notifikasi hanya untuk pesan baru yang chat-nya tertutup', () async {
      final chat = FakeChatService()..pemakai = rina.id;
      final notifikasi = FakeNotificationService();
      final o = dikerjakan(FakeOrderService());
      chat.masuk(o, budi.id, 'pesan lama');
      final kabar = KabarChatProvider(chat, notifikasi)..gantiAkun(rina.id);
      await jeda();
      expect(kabar.jumlah(o), 1);
      expect(notifikasi.tampil, isEmpty); // sudah ada sebelum dibuka

      chat.masuk(o, budi.id, 'Saya sudah dekat', nama: 'Budi Santoso');
      await jeda();
      expect(kabar.jumlah(o), 2);
      expect(notifikasi.tampil, ['Budi Santoso: Saya sudah dekat']);

      kabar.bukaChat(o.id);
      chat.masuk(o, budi.id, 'Di mana?');
      await jeda();
      expect(notifikasi.tampil, hasLength(1));

      // Ganti akun di HP yang sama: hitungan akun lama tidak ikut.
      kabar.gantiAkun(null);
      expect(kabar.jumlah(o), 0);
      chat.masuk(o, budi.id, 'Halo?');
      await jeda();
      expect(notifikasi.tampil, hasLength(1));
      kabar.dispose();
    });

    test('pesan dari mitra yang sudah diganti tidak dihitung', () async {
      final chat = FakeChatService()..pemakai = rina.id;
      final o = dikerjakan(FakeOrderService());
      chat.masuk(o, 'u-mitra-lama', 'Maaf, ban saya bocor');
      final kabar = KabarChatProvider(chat, FakeNotificationService())
        ..gantiAkun(rina.id);
      await jeda();
      expect(kabar.jumlah(o), 0);
      kabar.dispose();
    });
  });

  group('ChatProvider', () {
    ChatProvider buat(FakeChatService chat, FakeOrderService ps, Order o) =>
        ChatProvider(chat: chat, pesanan: ps, order: o, saya: rina.id);

    test(
      'gagal kirim lalu kirim ulang: satu pesan, foto sekali unggah',
      () async {
        final chat = FakeChatService()
          ..pemakai = rina.id
          ..gagalKirim = true;
        final pesanan = FakeOrderService();
        final cp = buat(chat, pesanan, dikerjakan(pesanan));
        await jeda();
        await cp.kirimFoto(Uint8List.fromList([1]));
        expect(cp.pesan.single.status, StatusKirim.gagal);
        expect(chat.pesan, isEmpty);

        chat.gagalKirim = false;
        await cp.kirimUlang(cp.pesan.single);
        await jeda();
        expect(cp.pesan.single.status, StatusKirim.terkirim);
        expect(chat.pesan, hasLength(1));
        expect(chat.unggahan, 1);
        cp.dispose();
      },
    );

    test('di latar: pesan masuk tidak langsung ditandai dibaca', () async {
      final chat = FakeChatService()..pemakai = rina.id;
      final pesanan = FakeOrderService();
      final o = dikerjakan(pesanan);
      final cp = buat(chat, pesanan, o)..aturTerlihat(false);
      await jeda();
      chat.masuk(o, budi.id, 'Halo');
      await jeda();
      expect(chat.dibaca, isEmpty);
      cp.aturTerlihat(true);
      await jeda();
      await jeda();
      expect(chat.dibaca, isNotEmpty);
      cp.dispose();
    });

    test('order berpindah mitra: percakapan lama ditutup', () async {
      final chat = FakeChatService()..pemakai = rina.id;
      final pesanan = FakeOrderService();
      final o = pesanan.tambahOrderTerbuka();
      pesanan.terimaOlehMitra(o.id);
      final cp = buat(chat, pesanan, pesanan.pesanan[o.id]!);
      await jeda();
      expect(cp.bisaKirim, isTrue);
      pesanan.ubahOlehMitra(o.id, OrderStatus.searching);
      await jeda();
      expect(cp.bisaKirim, isFalse);
      cp.dispose();
    });
  });

  group('Pelanggan', () {
    testWidgets('mengirim, menerima, dan melihat status dibaca', (t) async {
      final (uji, o) = await bukaChatPelanggan(t);
      expect(find.text('Belum ada pesan'), findsOneWidget);
      expect(find.text('Dikerjakan'), findsOneWidget);

      final kirim = find.byTooltip('Kirim pesan');
      expect(
        t
            .widget<IconButton>(
              find.ancestor(of: kirim, matching: find.byType(IconButton)).first,
            )
            .onPressed,
        isNull,
      );
      await t.enterText(find.byType(TextField), 'Saya di depan minimarket');
      await tunggu(t);
      await _ketuk(t, kirim);
      expect(find.text('Saya di depan minimarket'), findsOneWidget);
      expect(find.textContaining('Terkirim'), findsOneWidget);
      expect(find.text('Hari ini'), findsOneWidget);

      await _ketuk(t, find.text('Oke, ditunggu'));
      expect(uji.chat.pesan.last.isi, 'Oke, ditunggu');

      uji.chat.masuk(o, budi.id, 'Siap, saya sudah dekat');
      await tunggu(t);
      expect(find.text('Siap, saya sudah dekat'), findsOneWidget);
      expect(uji.chat.dibaca, contains(o.id));
      expect(uji.notifikasi.tampil, isEmpty); // chat sedang dibuka
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('gagal kirim ditampilkan dan bisa diulang', (t) async {
      final (uji, _) = await bukaChatPelanggan(t);
      uji.chat.gagalKirim = true;
      await _ketuk(t, find.text('Saya di sini'));
      final gagal = find.textContaining('Gagal terkirim');
      expect(gagal, findsOneWidget);
      uji.chat.gagalKirim = false;
      await _ketuk(t, gagal);
      expect(gagal, findsNothing);
      expect(uji.chat.pesan.single.isi, 'Saya di sini');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('gagal memuat: bukan "Belum ada pesan", bisa dimuat ulang', (
      t,
    ) async {
      final uji = Uji()
        ..chat.pemakai = rina.id
        ..chat.gagalMuat = true;
      final o = dikerjakan(uji.pesanan);
      uji.chat.masuk(o, budi.id, 'Halo');
      await bukaAplikasi(t, uji, rina);
      await tekan(t, 'Lacak');
      await _ketuk(t, find.byTooltip('Chat montir, 1 pesan belum dibaca'));
      expect(find.text('Belum ada pesan'), findsNothing);
      uji.chat.gagalMuat = false;
      await _ketuk(t, find.text('Muat Ulang'));
      expect(find.text('Halo'), findsOneWidget);
      expect(find.text('Muat Ulang'), findsNothing);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('angka belum dibaca di Lacak', (t) async {
      final uji = Uji()..chat.pemakai = rina.id;
      final o = dikerjakan(uji.pesanan);
      uji.chat.masuk(o, budi.id, 'Halo');
      uji.chat.masuk(o, budi.id, 'Saya di depan');
      await bukaAplikasi(t, uji, rina);
      await tekan(t, 'Lacak');
      final tombol = find.byTooltip('Chat montir, 2 pesan belum dibaca');
      expect(tombol, findsOneWidget);
      await _ketuk(t, tombol);
      await _ketuk(t, find.text('Lihat Pesanan'));
      expect(find.byTooltip('Chat montir'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('selesai selagi chat terbuka: chat ditutup, lalu Pembayaran', (
      t,
    ) async {
      final (uji, o) = await bukaChatPelanggan(t);
      uji.pesanan.ubahOlehMitra(o.id, OrderStatus.completed);
      await tunggu(t);
      expect(find.byType(ChatScreen), findsOneWidget); // tidak direbut
      expect(
        find.text('Pesanan sudah selesai. Chat ini hanya bisa dibaca.'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      await _ketuk(t, find.text('Lihat Pesanan'));
      await t.pumpAndSettle();
      expect(find.byType(ChatScreen), findsNothing);
      expect(find.text('Pembayaran & Ulasan'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('muat di HP kecil dengan teks diperbesar', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final (uji, o) = await bukaChatPelanggan(t, ukuran: const Size(360, 640));
      uji.chat.masuk(o, budi.id, 'Kalimat yang cukup panjang ' * 6);
      await tunggu(t);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  });

  testWidgets('mitra diberi tahu di Beranda, lalu membalas', (t) async {
    final uji = Uji()..chat.pemakai = budi.id;
    final o = dikerjakan(uji.pesanan);
    await bukaAplikasi(t, uji, budiOnline);
    uji.chat.masuk(o, rina.id, 'Pagar biru ya', nama: 'Rina Wulandari');
    await tunggu(t);
    expect(uji.notifikasi.tampil, contains('Rina Wulandari: Pagar biru ya'));

    await t.tap(find.text('Buka Order Aktif'));
    await tunggu(t);
    await _ketuk(t, find.byTooltip('Chat pelanggan, 1 pesan belum dibaca'));
    expect(find.text('Pagar biru ya'), findsOneWidget);
    await _ketuk(t, find.text('Siap, tunggu sebentar'));
    expect(uji.chat.pesan.last.senderId, budi.id);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('belum diterima mitra: tombol chat tidak ada', (t) async {
    final pesanan = FakeOrderService();
    expect(pesanan.tambahOrderTerbuka().bisaChat, isFalse);
    final o = dikerjakan(pesanan);
    expect(o.bisaChat, isTrue);
    pesanan.ubahOlehMitra(o.id, OrderStatus.completed);
    expect(pesanan.pesanan[o.id]!.bisaChat, isFalse);
  });
}
