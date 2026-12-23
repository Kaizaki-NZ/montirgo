// Bug yang ditemukan saat audit menyeluruh (23 Desember 2026), supaya tidak
// muncul lagi: internet putus, izin lokasi mitra, dan order yang berubah saat
// layarnya sedang ditutup.

import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/aliran.dart';
import 'package:montirgo/core/pesan_error.dart';
import 'package:montirgo/core/theme.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/providers/kabar_chat_provider.dart';
import 'package:montirgo/providers/koneksi_provider.dart';
import 'package:montirgo/providers/mitra_provider.dart';
import 'package:montirgo/providers/pesanan_aktif_provider.dart';
import 'package:montirgo/screens/partner/order_aktif_mitra_screen.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/services/order_service.dart';
import 'package:montirgo/widgets/banner_koneksi.dart';
import 'package:montirgo/widgets/foto_order.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'fakes.dart';

const _offline = SocketException('Failed host lookup');

class _PesananPutus extends FakeOrderService {
  bool putus = false;

  void _cek() {
    if (putus) throw _offline;
  }

  @override
  Future<Order> terima(String orderId) async {
    _cek();
    return super.terima(orderId);
  }

  @override
  Future<List<Order>> aktifMitra(String partnerId) async {
    _cek();
    return super.aktifMitra(partnerId);
  }

  @override
  Future<List<Order>> orderTerbuka() async {
    _cek();
    return super.orderTerbuka();
  }
}

class _MitraPutus extends FakeMitraService {
  bool putus = false;

  @override
  Future<Set<String>> layananSaya(String partnerId) async {
    if (putus) throw _offline;
    return super.layananSaya(partnerId);
  }
}

class _LokasiBertanya extends FakeLocationService {
  _LokasiBertanya(super.izin, this.jawaban);

  final IzinLokasi jawaban;
  int ditanya = 0;

  @override
  Future<IzinLokasi> mintaIzin() async {
    ditanya++;
    return izin = jawaban;
  }
}

class _Uji {
  _Uji({FakeLocationService? lokasi})
    : lokasi =
          lokasi ??
          FakeLocationService(
            IzinLokasi.diizinkan,
            posisi: const LatLng(-7.79, 110.37),
          );

  final pesanan = _PesananPutus();
  final mitra = _MitraPutus();
  final notifikasi = FakeNotificationService();
  final FakeLocationService lokasi;

  late final provider = MitraProvider(
    pesanan: pesanan,
    mitra: mitra,
    lokasi: lokasi,
    notifikasi: notifikasi,
    profil: budiOnline,
  );
}

const _sebentar = Duration(milliseconds: 500);

void main() {
  group('aliranAwet', () {
    testWidgets('menyambung lagi setelah aliran tertutup', (tester) async {
      var ke = 0;
      final hasil = <int>[];
      final galat = <Object>[];
      final sub = aliranAwet(() {
        ke++;
        return ke == 1 ? Stream<int>.error(_offline) : Stream.value(ke);
      }).listen(hasil.add, onError: galat.add);
      await tester.pump();
      expect(galat, hasLength(1));
      expect(hasil, isEmpty);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(hasil, [2]);

      unawaited(sub.cancel());
      await tester.pump(const Duration(seconds: 10));
      expect(ke, 2); // berhenti menyambung setelah dibatalkan
    });
  });

  group('banner koneksi', () {
    testWidgets('muncul setelah dua kali gagal, hilang saat pulih', (
      tester,
    ) async {
      var ada = true;
      final koneksi = KoneksiProvider(() async => ada);
      var dimuatUlang = 0;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: koneksi,
          child: MaterialApp(
            theme: lightTheme,
            builder: (_, child) => BannerKoneksi(child: child!),
            home: _LayarUji(onPulih: () => dimuatUlang++),
          ),
        ),
      );
      const teks = 'Tidak ada koneksi internet';
      expect(find.text(teks), findsNothing);

      ada = false;
      await tester.pump(const Duration(seconds: 8)); // gagal pertama
      await tester.pump();
      expect(find.text(teks), findsNothing);
      await tester.pump(const Duration(seconds: 2)); // gagal kedua
      await tester.pump();
      expect(find.text(teks), findsOneWidget);
      expect(find.text('isi layar'), findsOneWidget);
      expect(dimuatUlang, 0);

      ada = true;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pump();
      await tester.pump();
      expect(find.text(teks), findsNothing);
      expect(dimuatUlang, 1);

      await tester.pumpWidget(const SizedBox());
      koneksi.dispose();
    });
  });

  group('pesan error', () {
    test('pesan teknis database tidak ditampilkan', () {
      const teknis = PostgrestException(
        message: 'value "99999999999" is out of range for type integer',
        code: '22003',
      );
      expect(pesanError(teknis), isNot(contains('out of range')));
      expect(ditolakServer(teknis), isFalse);
      expect(ditolakServer(_offline), isFalse);
    });
  });

  group('Beranda mitra', () {
    testWidgets('Terima saat internet putus: order tetap ditawarkan', (
      tester,
    ) async {
      final uji = _Uji();
      await uji.provider.mulai();
      final o = uji.pesanan.tambahOrderTerbuka();
      await tester.pump(_sebentar);
      expect(uji.provider.orderMasuk, hasLength(1));

      uji.pesanan.putus = true;
      expect(await uji.provider.terima(o), contains('koneksi'));
      expect(uji.provider.orderMasuk, hasLength(1));

      uji.pesanan.putus = false;
      expect(await uji.provider.terima(o), isNull);
      expect(uji.provider.aktif?.id, o.id);
      uji.provider.dispose();
    });

    testWidgets('sedang menangani order: tidak ditawari order lain', (
      tester,
    ) async {
      final uji = _Uji();
      await uji.provider.mulai();
      final o = uji.pesanan.tambahOrderTerbuka();
      await tester.pump(_sebentar);
      await uji.provider.terima(o);
      await tester.pump(_sebentar);
      uji.notifikasi.tampil.clear();

      uji.pesanan.tambahOrderTerbuka();
      await tester.pump(_sebentar);
      expect(uji.provider.orderMasuk, isEmpty);
      expect(uji.notifikasi.tampil, isEmpty);

      // Order pertama batal: tawaran yang menunggu langsung muncul.
      await uji.pesanan.batalkan(o.id, catatan: 'Sudah beres');
      await tester.pump(const Duration(seconds: 16));
      expect(uji.provider.orderMasuk, hasLength(1));
      uji.provider.dispose();
    });

    testWidgets('pelanggan membatalkan saat mitra di Beranda: diberi tahu', (
      tester,
    ) async {
      final uji = _Uji();
      await uji.provider.mulai();
      final o = uji.pesanan.tambahOrderTerbuka();
      await tester.pump(_sebentar);
      await uji.provider.terima(o);
      uji.notifikasi.tampil.clear();

      await uji.pesanan.batalkan(o.id, catatan: 'Sudah ditolong teman');
      await tester.pump(const Duration(seconds: 16));
      expect(uji.provider.aktif, isNull);
      expect(uji.notifikasi.tampil, hasLength(1));
      expect(
        uji.notifikasi.tampil.single,
        contains('Order dibatalkan pelanggan'),
      );
      uji.provider.dispose();
    });

    testWidgets('posisi tetap terkirim setelah layar Order Aktif ditutup', (
      tester,
    ) async {
      final uji = _Uji();
      await uji.provider.mulai();
      final o = uji.pesanan.tambahOrderTerbuka();
      await tester.pump(_sebentar);
      await uji.provider.terima(o);

      final pengurus = uji.provider.bukaOrder(uji.provider.aktif!);
      await pengurus.majukan();
      await tester.pump(_sebentar);
      uji.provider.tutupOrder(o.id);
      await uji.provider.segarkanAktif();
      expect(uji.provider.aktif?.status, OrderStatus.onTheWay);

      uji.pesanan.posisiTerkirim.clear();
      await tester.pump(const Duration(seconds: 11));
      expect(uji.pesanan.posisiTerkirim.length, greaterThanOrEqualTo(2));

      // Dibuka lagi: layar memakai pengurus yang sama.
      expect(uji.provider.bukaOrder(o), same(pengurus));

      await uji.pesanan.batalkan(o.id, catatan: 'Batal');
      uji.provider.tutupOrder(o.id);
      await tester.pump(const Duration(seconds: 16));
      uji.pesanan.posisiTerkirim.clear();
      await tester.pump(const Duration(seconds: 11));
      expect(uji.pesanan.posisiTerkirim, isEmpty);
      uji.provider.dispose();
    });

    testWidgets('izin lokasi diminta; tanpa izin order tidak ditawarkan', (
      tester,
    ) async {
      final ditolak = _LokasiBertanya(
        IzinLokasi.belumDiizinkan,
        IzinLokasi.belumDiizinkan,
      );
      final uji = _Uji(lokasi: ditolak);
      uji.pesanan.tambahOrderTerbuka();
      await uji.provider.mulai();
      await tester.pump(_sebentar);
      expect(ditolak.ditanya, 1);
      expect(uji.provider.butuhLokasi, isTrue);
      expect(uji.provider.orderMasuk, isEmpty);
      expect(uji.notifikasi.tampil, isEmpty);

      ditolak.izin = IzinLokasi.diizinkan; // diaktifkan di Pengaturan
      await uji.provider.aturLokasi();
      await tester.pump(_sebentar);
      expect(uji.provider.butuhLokasi, isFalse);
      expect(uji.provider.orderMasuk.single.jarakKm, isNotNull);
      uji.provider.dispose();
    });

    testWidgets('dibuka tanpa internet: pulih sendiri setelah tersambung', (
      tester,
    ) async {
      final uji = _Uji();
      uji.pesanan.putus = true;
      uji.mitra.putus = true;
      uji.mitra.layanan = {'p-lain'};
      await uji.provider.mulai();
      expect(uji.provider.galat, contains('koneksi'));

      uji.pesanan.putus = false;
      uji.pesanan.tambahOrderTerbuka(); // bukan layanan mitra ini
      await tester.pump(const Duration(seconds: 16));
      expect(uji.provider.galat, isNull);
      expect(uji.provider.orderMasuk, isEmpty); // layanan belum diketahui

      uji.mitra.putus = false;
      await tester.pump(const Duration(seconds: 16));
      expect(uji.provider.orderMasuk, isEmpty); // tetap bukan layanannya
      uji.provider.dispose();
    });
  });

  testWidgets('Order Aktif menampilkan foto kerusakan dari pelanggan', (
    tester,
  ) async {
    PetaOsm.tileAktif = false;
    final uji = _Uji();
    final order = Order(
      id: 'o-foto',
      customerId: rina.id,
      partnerId: budi.id,
      packageId: 'p-ban-m',
      serviceType: uji.pesanan.tambahOrderTerbuka().serviceType,
      status: OrderStatus.accepted,
      pickupLat: -7.796,
      pickupLng: 110.37,
      issuePhotoPath: 'o-foto/kendala.jpg',
      createdAt: clock.now(),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OrderService>.value(value: uji.pesanan),
          ChangeNotifierProvider.value(value: uji.provider),
          ChangeNotifierProvider(
            create: (_) => KabarChatProvider(FakeChatService(), uji.notifikasi),
          ),
        ],
        child: MaterialApp(
          theme: lightTheme,
          home: OrderAktifMitraScreen(pengurus: uji.provider.bukaOrder(order)),
        ),
      ),
    );
    await tester.pump(_sebentar);
    expect(
      find.byWidgetPredicate(
        (w) => w is FotoOrder && w.path == 'o-foto/kendala.jpg',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    uji.provider.dispose();
  });

  testWidgets('kartu "Mencari montir…" tertutup sendiri setelah waktu habis', (
    tester,
  ) async {
    final pesanan = FakeOrderService();
    final aktif = PesananAktifProvider(pesanan, FakeNotificationService())
      ..gantiAkun(rina.id);
    final o = pesanan.tambahOrderTerbuka();
    await aktif.muat();
    expect(aktif.order?.status, OrderStatus.searching);

    await tester.pump(const Duration(minutes: 3, seconds: 6));
    await tester.pump();
    expect(pesanan.pesanan[o.id]!.cancelReason, CancelReason.noPartner);
    expect(aktif.order?.status, isNot(OrderStatus.searching));
    aktif.dispose();
  });
}

class _LayarUji extends StatefulWidget {
  const _LayarUji({required this.onPulih});

  final VoidCallback onPulih;

  @override
  State<_LayarUji> createState() => _LayarUjiState();
}

class _LayarUjiState extends State<_LayarUji> with SaatPulih {
  @override
  void saatPulih() => widget.onPulih();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('isi layar'));
}
