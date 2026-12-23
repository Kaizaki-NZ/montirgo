import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/core/invoice.dart';
import 'package:montirgo/core/pesan_lokasi.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/models/kontak_darurat.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/providers/auth_provider.dart';
import 'package:montirgo/screens/customer/bayar_ulasan_screen.dart';
import 'package:montirgo/screens/customer/invoice_screen.dart';
import 'package:montirgo/screens/customer/lacak_montir_screen.dart';
import 'package:montirgo/screens/customer/pilih_lokasi_screen.dart';
import 'package:montirgo/services/bagikan_service.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/peta_osm.dart';
import 'package:montirgo/widgets/status_chip.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Selasa 22 Des 2026, 09.30 WIB.
final _sekarang = DateTime.utc(2026, 12, 22, 2, 30);

class Uji {
  Uji({FakeDataPribadiService? data}) : data = data ?? FakeDataPribadiService();

  final FakeDataPribadiService data;
  final pesanan = FakeOrderService();
  final bagikan = FakeBagikanService();
  final lokasi = FakeLocationService(IzinLokasi.diizinkan);
}

Future<void> bukaAplikasi(
  WidgetTester tester,
  Uji uji, {
  Size ukuran = const Size(411, 1400),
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
        favorit: FakeFavoritService(),
        dataPribadi: uji.data,
        notifikasi: FakeNotificationService(),
      ),
      lokasi: uji.lokasi,
      bagikan: uji.bagikan,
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

Future<void> bukaTab(WidgetTester tester, String nama) => tekan(
  tester,
  find.descendant(of: find.byType(NavigationBar), matching: find.text(nama)),
);

Future<T?> dorong<T>(WidgetTester tester, Widget layar) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  T? hasil;
  navigator
      .push<T>(MaterialPageRoute(builder: (_) => layar))
      .then((h) => hasil = h);
  await tester.pumpAndSettle();
  return hasil;
}

Order pesanan({
  String status = 'on_the_way',
  int? harga,
  int estimasi = 31000,
  String bayar = 'unpaid',
  String metode = 'cash',
  int? ditahan,
  bool diulas = false,
}) => Order.fromMap({
  'id': '3fa85f64-5717-4562-b3fc-2c963f66afa6',
  'customer_id': rina.id,
  'partner_id': 'u-budi',
  'service_type': 'emergency',
  'package_id': 'p',
  'status': status,
  'pickup_lat': -7.79,
  'pickup_lng': 110.37,
  'issue_category': 'Ban bocor',
  'estimated_price': estimasi,
  'final_price': harga,
  'payment_status': bayar,
  'payment_method': metode,
  'held_amount': ditahan,
  'created_at': '2026-12-20T02:00:00Z',
  'completed_at': harga == null ? null : '2026-12-20T03:00:00Z',
  'service_catalog': {'name': 'Ban bocor (motor)', 'vehicle_type': 'motor'},
  'vehicles': {'brand': 'Honda', 'model': 'Beat', 'plate_number': 'AB 1234 XY'},
  'mitra': {
    'full_name': 'Budi Santoso',
    'phone': '0812',
    'rating_avg': 4.67,
    'partner_type': 'montir',
  },
  if (diulas) 'reviews': {'id': 'r'},
});

void dengan(String nama, Future<void> Function(WidgetTester) isi) =>
    testWidgets(nama, (t) => withClock(Clock.fixed(_sekarang), () => isi(t)));

void main() {
  group('alamat tersimpan', () {
    dengan('tambah lewat peta, ubah, lalu hapus', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji);
      await bukaTab(tester, 'Akun');
      await tekan(tester, find.text('Alamat Tersimpan'));
      expect(find.text('Belum ada alamat'), findsOneWidget);

      await tekan(tester, find.text('Tambah Alamat'));
      await tekan(tester, find.text('Simpan Alamat'));
      expect(find.text('Isi nama alamat, mis. Rumah.'), findsOneWidget);
      await tekan(tester, find.text('Rumah'));
      await tekan(tester, find.text('Simpan Alamat'));
      expect(find.text('Tentukan titiknya di peta dulu.'), findsOneWidget);

      await tekan(tester, find.text('Pilih di Peta'));
      await tekan(tester, find.text('Pakai Titik Ini'));
      expect(find.text('Jl. Malioboro, Yogyakarta'), findsOneWidget);
      await tekan(tester, find.text('Simpan Alamat'));
      expect(uji.data.alamat.single.label, 'Rumah');
      expect(uji.data.alamat.single.titik, uji.lokasi.posisi);
      expect(find.text('Jl. Malioboro, Yogyakarta'), findsOneWidget);

      await tekan(tester, find.text('Rumah'));
      await tester.enterText(find.byType(TextFormField).first, 'Rumah Ibu');
      await tekan(tester, find.text('Simpan Alamat'));
      expect(uji.data.alamat.single.label, 'Rumah Ibu');

      await tekan(tester, find.text('Rumah Ibu'));
      await tekan(tester, find.byTooltip('Hapus alamat'));
      await tekan(tester, find.text('Batal'));
      expect(uji.data.alamat, hasLength(1));
      await tekan(tester, find.byTooltip('Hapus alamat'));
      await tekan(tester, find.text('Hapus'));
      expect(uji.data.alamat, isEmpty);
      expect(find.text('Belum ada alamat'), findsOneWidget);
    });

    dengan('jadi pilihan cepat di Pilih Lokasi, termasuk patokannya', (
      tester,
    ) async {
      await bukaAplikasi(
        tester,
        Uji(data: FakeDataPribadiService(alamat: [rumah])),
      );
      LokasiTerpilih? hasil;
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push<LokasiTerpilih>(
            MaterialPageRoute(builder: (_) => const PilihLokasiScreen()),
          )
          .then((h) => hasil = h);
      await tester.pumpAndSettle();
      await tekan(tester, find.text('Rumah'));
      expect(find.text(rumah.alamat!), findsOneWidget);
      await tekan(tester, find.text('Pakai Lokasi Ini'));
      expect(hasil!.titik, rumah.titik);
      expect(hasil!.alamat, rumah.alamat);
    });

    dengan('gagal menyimpan: isian tetap ada dan sebabnya tampil', (
      tester,
    ) async {
      final uji = Uji(data: FakeDataPribadiService(alamat: [rumah]));
      await bukaAplikasi(tester, uji);
      await bukaTab(tester, 'Akun');
      await tekan(tester, find.text('Alamat Tersimpan'));
      await tekan(tester, find.text('Rumah'));
      uji.data.galat = StateError('putus');
      await tekan(tester, find.text('Simpan Alamat'));
      expect(find.textContaining('Terjadi kesalahan'), findsOneWidget);
      expect(find.text(rumah.alamat!), findsOneWidget);
    });

    dengan('daftar yang gagal dimuat bisa dicoba lagi', (tester) async {
      final uji = Uji(data: FakeDataPribadiService(alamat: [rumah]))
        ..data.galat = StateError('putus');
      await bukaAplikasi(tester, uji);
      await bukaTab(tester, 'Akun');
      await tekan(tester, find.text('Alamat Tersimpan'));
      expect(find.text('Belum ada alamat'), findsNothing);
      uji.data.galat = null;
      await tekan(tester, find.text('Coba Lagi'));
      expect(find.text('Rumah'), findsOneWidget);
    });
  });

  group('kontak darurat', () {
    dengan('nomor diperiksa, dirapikan, dan paling banyak tiga', (
      tester,
    ) async {
      final uji = Uji(
        data: FakeDataPribadiService(
          kontak: const [
            ibu,
            KontakDarurat(id: 'k2', nama: 'Kakak', hp: '081234567890'),
          ],
        ),
      );
      await bukaAplikasi(tester, uji);
      await bukaTab(tester, 'Akun');
      await tekan(tester, find.text('Kontak Darurat'));
      await tekan(tester, find.text('Tambah Kontak'));
      final isian = find.byType(TextFormField);
      await tester.enterText(isian.first, 'Adik');
      await tester.enterText(isian.last, '12345');
      await tekan(tester, find.text('Simpan Kontak'));
      expect(find.textContaining('diawali 08 atau +628'), findsOneWidget);
      await tester.enterText(isian.last, '0813-1111 2222');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(uji.data.kontak.last.hp, '081311112222');
      expect(find.textContaining('Sudah 3'), findsOneWidget);
      final tombol = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Tambah Kontak'),
      );
      expect(tombol.onPressed, isNull);
    });
  });

  group('SOS', () {
    Future<Uji> bukaSos(
      WidgetTester tester, {
      bool gps = true,
      List<KontakDarurat> kontak = const [ibu],
      Size ukuran = const Size(411, 1400),
      double skala = 1,
    }) async {
      final uji = Uji(data: FakeDataPribadiService(kontak: kontak));
      await bukaAplikasi(tester, uji, ukuran: ukuran, skala: skala);
      if (!gps) uji.lokasi.posisi = null;
      final o = pesanan();
      uji.pesanan.pesanan[o.id] = o;
      await dorong<void>(tester, LacakMontirScreen(order: o));
      await tester.tap(find.text('SOS'));
      await tester.pumpAndSettle();
      return uji;
    }

    dengan('membuka sheet tidak menghubungi siapa pun', (tester) async {
      final uji = await bukaSos(tester);
      expect(find.text('Bagikan Lokasi'), findsOneWidget);
      expect(uji.bagikan.ditelepon, isEmpty);
      expect(uji.bagikan.kirimWhatsApp, isEmpty);
      expect(uji.bagikan.teksDibagikan, isEmpty);
    });

    dengan('kirim lokasi berisi posisi GPS dan data montir', (tester) async {
      final uji = await bukaSos(tester);
      await tekan(tester, find.text('Kirim Lokasi'));
      final (hp, isi) = uji.bagikan.kirimWhatsApp.single;
      expect(hp, ibu.hp);
      expect(isi, contains('Posisiku pukul'));
      expect(isi, contains('?q=-7.795600,110.369500'));
      expect(isi, contains('Montir: Budi Santoso'));
      expect(isi, contains('Honda Beat AB 1234 XY'));
      await tekan(tester, find.text('Bagikan'));
      expect(uji.bagikan.teksDibagikan.single, isi);
    });

    dengan('tanpa GPS yang dikirim titik jemput, dan ditulis begitu', (
      tester,
    ) async {
      final uji = await bukaSos(tester, gps: false);
      expect(find.textContaining('GPS belum ditemukan'), findsOneWidget);
      await tekan(tester, find.text('Kirim Lokasi'));
      final isi = uji.bagikan.kirimWhatsApp.single.$2;
      expect(isi, contains('Titik jemputku pukul'));
      expect(isi, contains('?q=-7.790000,110.370000'));
    });

    dengan('telepon 112 dan kontak; gagal dibuka memberi jalan lain', (
      tester,
    ) async {
      final uji = await bukaSos(tester);
      await tekan(tester, find.text('Telepon 112'));
      await tekan(tester, find.byTooltip('Telepon Ibu'));
      expect(uji.bagikan.ditelepon, ['112', ibu.hp]);
      uji.bagikan.bisaBuka = false;
      await tekan(tester, find.text('Kirim Lokasi'));
      expect(find.textContaining('WhatsApp tidak bisa dibuka'), findsOneWidget);
    });

    dengan('tanpa kontak: bisa menambah dari sini', (tester) async {
      final uji = await bukaSos(tester, kontak: const []);
      await tekan(tester, find.text('Tambah Kontak'));
      await tester.enterText(find.byType(TextFormField).first, 'Ibu');
      await tester.enterText(find.byType(TextFormField).last, ibu.hp);
      await tekan(tester, find.text('Simpan Kontak'));
      expect(uji.data.kontak, hasLength(1));
      expect(find.text('Kirim Lokasi'), findsOneWidget);
    });

    dengan('tautan disalin', (tester) async {
      final salinan = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (panggilan) async {
          if (panggilan.method == 'Clipboard.setData') {
            salinan.add((panggilan.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      await bukaSos(tester);
      await tekan(tester, find.text('Salin Tautan'));
      expect(salinan, ['https://maps.google.com/?q=-7.795600,110.369500']);
      expect(find.text('Tersalin'), findsOneWidget);
    });

    dengan('muat di HP kecil dengan huruf besar', (tester) async {
      final uji = await bukaSos(
        tester,
        ukuran: const Size(360, 640),
        skala: 1.5,
      );
      expect(tester.takeException(), isNull);
      // Selalu terlihat, tanpa menggulir.
      await tester.tap(find.text('Telepon 112'));
      expect(uji.bagikan.ditelepon, ['112']);
      expect(tester.takeException(), isNull);
    });
  });

  group('invoice', () {
    test('jumlah baris rincian selalu sama dengan total', () {
      for (final harga in [31000, 45000, 25000]) {
        final o = pesanan(status: 'completed', harga: harga, bayar: 'paid');
        final jumlah = o.rincianInvoice.fold(0, (a, b) => a + b.$2);
        expect(jumlah, harga);
      }
    });

    test('nomor tetap dan hanya untuk pesanan lunas', () {
      final o = pesanan(status: 'completed', harga: 31000, bayar: 'paid');
      expect(o.nomorInvoice, 'INV/MG/2026/3FA85F64');
      expect(o.punyaInvoice, isTrue);
      expect(pesanan().punyaInvoice, isFalse);
      expect(pesanan(status: 'completed', harga: 1).punyaInvoice, isFalse);
    });

    dengan('dibuka dari Riwayat, rinciannya benar', (tester) async {
      final uji = Uji();
      final o = pesanan(
        status: 'completed',
        harga: 45000,
        bayar: 'paid',
        diulas: true,
      );
      uji.pesanan.pesanan[o.id] = o;
      await bukaAplikasi(tester, uji);
      await bukaTab(tester, 'Pesanan');
      await tekan(tester, find.text('Riwayat'));
      await tekan(tester, find.text('Lihat Invoice'));
      expect(find.widgetWithText(StatusChip, 'LUNAS'), findsOneWidget);
      expect(find.text('Rina Wulandari'), findsOneWidget);
      expect(find.text('AB 1234 XY'), findsOneWidget);
      expect(find.text('Rp31.000'), findsOneWidget);
      expect(find.text('Rp14.000'), findsOneWidget);
      expect(find.text('Rp45.000'), findsOneWidget);
    });

    dengan('digital: uang di awal, sisa kembali, dan ditulis simulasi', (
      tester,
    ) async {
      await bukaAplikasi(tester, Uji());
      final o = pesanan(
        status: 'completed',
        harga: 25000,
        bayar: 'paid',
        metode: 'digital',
        ditahan: 31000,
      );
      await dorong<void>(tester, BayarUlasanScreen(order: o));
      await tekan(tester, find.text('Lihat Invoice'));
      expect(find.text('Digital (simulasi)'), findsOneWidget);
      expect(find.text('-Rp6.000'), findsOneWidget);
      expect(find.text('Dikembalikan'), findsOneWidget);
      expect(find.text('Rp6.000'), findsOneWidget);
    });

    dengan('dibagikan sebagai gambar PNG', (tester) async {
      final uji = Uji();
      await bukaAplikasi(tester, uji, ukuran: const Size(360, 640), skala: 1.5);
      final o = pesanan(status: 'completed', harga: 45000, bayar: 'paid');
      await dorong<void>(tester, InvoiceScreen(order: o));
      expect(tester.takeException(), isNull);
      // Menggambar ke PNG butuh waktu sungguhan, bukan jam tes.
      await tester.runAsync(() async {
        await tester.tap(find.text('Bagikan Invoice'));
        for (var i = 0; i < 50 && uji.bagikan.gambarDibagikan.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      final (nama, png) = uji.bagikan.gambarDibagikan.single;
      expect(nama, 'INV-MG-2026-3FA85F64.png');
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
    });
  });

  test('nomor WhatsApp dan tautan peta', () {
    expect(
      tautanWhatsApp('0812-3456', 'a b\nc').toString(),
      'https://wa.me/628123456?text=a%20b%0Ac',
    );
    expect(tautanWhatsApp('+62812', 'x').path, '/62812');
    expect(
      tautanPeta(const LatLng(-7.5, 110)),
      'https://maps.google.com/?q=-7.500000,110.000000',
    );
  });
}
