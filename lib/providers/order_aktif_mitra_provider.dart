// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../core/format.dart';
import '../core/pesan_error.dart';
import '../models/order.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/order_service.dart';

/// Order Aktif mitra (layar 9): satu tombol besar yang memajukan status,
/// mengirim posisi mitra selama menuju lokasi, dan alat demo Simulasi
/// Perjalanan (desain teknis 2.2).
class OrderAktifMitraProvider extends ChangeNotifier {
  OrderAktifMitraProvider({
    required OrderService pesanan,
    required LocationService lokasi,
    required NotificationService notifikasi,
    required Order order,
    required String partnerId,
    LatLng? posisiAwal,
  }) : _pesanan = pesanan,
       _lokasi = lokasi,
       _notifikasi = notifikasi,
       _order = order,
       _partnerId = partnerId,
       _posisi = posisiAwal {
    _sub = _pesanan.pantau(order.id).listen(_terima, onError: (_) {});
    if (bergerak) _mulaiKirimPosisi();
  }

  final OrderService _pesanan;
  final LocationService _lokasi;
  final NotificationService _notifikasi;
  final String _partnerId;
  late final StreamSubscription<Order> _sub;

  Order _order;
  LatLng? _posisi;
  bool _memproses = false;
  String? _galat;
  Timer? _kirim;
  Timer? _simulasi;
  int _langkahSimulasi = 0;

  /// Setelah Simulasi dipakai, GPS asli tidak boleh menimpa posisinya sampai
  /// status berikutnya (kalau tidak, titik mitra melompat balik).
  bool _posisiDariSimulasi = false;
  bool _dibuang = false;

  static const jumlahLangkahSimulasi = 30;

  Order get order => _order;
  LatLng? get posisi => _posisi;
  bool get memproses => _memproses;
  String? get galat => _galat;
  bool get sedangSimulasi => _simulasi != null;

  /// Posisi dikirim selama mitra bergerak: menuju lokasi, dan (Derek) selama
  /// mengantar kendaraan ke tujuan. Alat demo Simulasi mengikuti aturan ini.
  bool get bergerak =>
      _order.status == OrderStatus.onTheWay ||
      (_order.derek && _order.status == OrderStatus.inProgress);

  /// Kendaraan sedang dikerjakan dan belum ada saran derek yang berjalan.
  bool get bisaSarankanDerek =>
      _order.status == OrderStatus.inProgress &&
      !_order.derek &&
      !_order.menungguJawabanDerek &&
      !_order.menungguJawabanHarga &&
      !_order.derekDisetujui;

  /// Pelanggan membatalkan saat mitra masih di jalan.
  bool get dibatalkanPelanggan =>
      _order.status == OrderStatus.cancelled &&
      _order.cancelReason == CancelReason.customer;

  /// Label tombol utama: selalu menyebut langkah berikutnya (MASTER.md 9).
  String? get labelTombol => switch (_order.status) {
    OrderStatus.accepted => 'Berangkat ke Lokasi',
    OrderStatus.onTheWay when _order.derek => 'Sudah Dimuat, Antar ke Tujuan',
    OrderStatus.onTheWay => 'Sudah Sampai, Mulai Kerjakan',
    OrderStatus.inProgress when _order.menungguJawabanHarga => null,
    OrderStatus.inProgress when _order.derek => 'Sudah Sampai Tujuan',
    OrderStatus.inProgress when _order.menungguJawabanDerek => null,
    OrderStatus.inProgress when _order.derekDisetujui => 'Foto & Tutup Order',
    OrderStatus.inProgress => 'Selesai',
    _ => null,
  };

  String get langkahBerikutnya => switch (_order.status) {
    OrderStatus.accepted when _order.scheduledAt != null =>
      'Berangkat sesuai jadwal ${formatJadwal(_order.scheduledAt!)}.',
    OrderStatus.accepted => 'Tekan Berangkat saat kamu mulai jalan.',
    OrderStatus.onTheWay when _order.derek =>
      'Setelah kendaraan dimuat, tekan "Sudah Dimuat, Antar ke Tujuan".',
    OrderStatus.onTheWay =>
      'Setelah sampai, tekan "Sudah Sampai, Mulai Kerjakan".',
    OrderStatus.inProgress when _order.menungguJawabanHarga =>
      'Tunggu jawaban pelanggan. Kamu diberi tahu begitu ia menjawab.',
    OrderStatus.inProgress
        when _order.ajuanHarga?.jawaban == JawabanHarga.disetujui &&
            !_order.derekDisetujui =>
      'Pelanggan setuju ${formatRupiah(_order.ajuanHarga!.harga)}. Setelah '
          'beres, foto hasilnya dan isi harga final.',
    OrderStatus.inProgress
        when _order.ajuanHarga?.jawaban == JawabanHarga.ditolak &&
            !_order.menungguJawabanDerek &&
            !_order.derekDisetujui =>
      'Pelanggan menolak harga ${formatRupiah(_order.ajuanHarga!.harga)}. '
          'Bicarakan lewat chat, atau selesaikan dengan harga paling tinggi '
          '${formatRupiah(_order.batasHarga)}.',
    OrderStatus.inProgress when _order.derek =>
      'Antar kendaraan ke tujuan, lalu foto dan isi harga final.',
    OrderStatus.inProgress when _order.menungguJawabanDerek =>
      'Tunggu jawaban pelanggan. Kamu diberi tahu begitu ia menjawab.',
    OrderStatus.inProgress when _order.derekDisetujui =>
      'Pelanggan setuju. Foto kondisi kendaraan, lalu tutup order.',
    OrderStatus.inProgress when _order.derekDitolak =>
      'Pelanggan memilih tanpa derek. Kerjakan yang bisa di tempat, lalu '
          'foto dan isi harga final.',
    OrderStatus.inProgress =>
      'Setelah beres, foto hasil kerja dan isi harga final.',
    OrderStatus.completed => 'Order selesai. Pendapatan masuk ke riwayatmu.',
    _ => 'Order ini tidak aktif lagi.',
  };

  /// Kabar dari pemuatan berkala, bila realtime belum sampai. Pemuatan bisa
  /// tertinggal dari tombol yang baru ditekan, jadi hanya kemajuan yang
  /// diambil: status lebih lanjut, dibatalkan, atau jawaban pelanggan atas
  /// saran derek dan ajuan harga.
  void sinkron(Order terbaru) {
    if (_memproses) return;
    final maju =
        terbaru.status.index > _order.status.index || !terbaru.status.ditangani;
    final dijawab =
        _order.menungguJawabanDerek &&
            (terbaru.derekDisetujui || terbaru.derekDitolak) ||
        _order.menungguJawabanHarga && _hargaDijawab(terbaru);
    if (maju || dijawab) _terima(terbaru);
  }

  static bool _hargaDijawab(Order o) =>
      o.ajuanHarga != null && o.ajuanHarga!.jawaban != JawabanHarga.menunggu;

  void _terima(Order masuk) {
    final lama = _order.status;
    final menungguHarga = _order.menungguJawabanHarga;
    final menunggu = _order.menungguJawabanDerek;
    _order = masuk.lengkapiDari(_order);
    if (lama != _order.status && dibatalkanPelanggan) {
      _hentikanKirim();
      HapticFeedback.mediumImpact();
      _notifikasi.tampilkan(
        id: _order.id.hashCode,
        judul: 'Order dibatalkan pelanggan',
        isi: _order.cancelNote ?? 'Pelanggan membatalkan order ini.',
      );
    }
    if (menunggu && (_order.derekDisetujui || _order.derekDitolak)) {
      HapticFeedback.mediumImpact();
      _notifikasi.tampilkan(
        id: _order.id.hashCode,
        judul: _order.derekDisetujui
            ? 'Pelanggan setuju diderek'
            : 'Pelanggan menolak derek',
        isi: langkahBerikutnya,
      );
    }
    if (menungguHarga && _hargaDijawab(_order)) {
      HapticFeedback.mediumImpact();
      _notifikasi.tampilkan(
        id: _order.id.hashCode,
        judul: _order.ajuanHarga!.jawaban == JawabanHarga.disetujui
            ? 'Pelanggan setuju harganya'
            : 'Pelanggan menolak harganya',
        isi: langkahBerikutnya,
      );
    }
    notifyListeners();
  }

  /// accepted → on_the_way → in_progress. Selesai lewat [selesai].
  Future<bool> majukan() async {
    final tujuan = switch (_order.status) {
      OrderStatus.accepted => OrderStatus.onTheWay,
      OrderStatus.onTheWay => OrderStatus.inProgress,
      _ => null,
    };
    if (tujuan == null) return false;
    final berhasil = await _jalankan(
      () => _pesanan.ubahStatus(_order.id, tujuan),
    );
    if (berhasil) {
      _hentikanKirim();
      if (bergerak) _mulaiKirimPosisi();
    }
    return berhasil;
  }

  /// Selesai: unggah foto bukti, lalu RPC menghitung potongan 10%.
  Future<bool> selesai({
    required Uint8List foto,
    required int hargaFinal,
    int? odometerKm,
  }) {
    return _jalankan(() async {
      final path = await _pesanan.unggahBukti(_order.id, foto);
      return _pesanan.ubahStatus(
        _order.id,
        OrderStatus.completed,
        hargaFinal: hargaFinal,
        pathBukti: path,
        odometerKm: odometerKm,
      );
    });
  }

  /// Kendaraan tidak bisa diperbaiki di tempat: pelanggan diminta menyetujui
  /// derek ke [tujuan].
  Future<bool> sarankanDerek({
    required String alasan,
    required LatLng tujuan,
    String? alamatTujuan,
  }) => _jalankan(
    () => _pesanan.sarankanDerek(
      _order.id,
      alasan: alasan,
      tujuan: tujuan,
      alamatTujuan: alamatTujuan,
    ),
  );

  /// Menarik saran derek selama pelanggan belum menjawab.
  Future<bool> tarikSaranDerek() =>
      _jalankan(() => _pesanan.jawabDerek(_order.id, setuju: false));

  /// Harga di atas [Order.batasHarga]: pelanggan diminta menyetujuinya dulu.
  Future<bool> ajukanHarga({required int harga, required String alasan}) =>
      _jalankan(
        () => _pesanan.ajukanHarga(_order.id, harga: harga, alasan: alasan),
      );

  /// Menarik ajuan harga selama pelanggan belum menjawab.
  Future<bool> tarikHarga() =>
      _jalankan(() => _pesanan.jawabHarga(_order.id, setuju: false));

  /// Mitra membatalkan (wajib alasan). Order Darurat kembali dicarikan
  /// mitra lain oleh database; Servis Berkala dibatalkan dan pelanggan
  /// memilih mitra lain.
  Future<bool> batalkan(String alasan) async {
    final berhasil = await _jalankan(
      () => _pesanan.batalkan(_order.id, catatan: alasan),
    );
    if (berhasil) _hentikanKirim();
    return berhasil;
  }

  Future<bool> _jalankan(Future<Order> Function() aksi) async {
    _memproses = true;
    _galat = null;
    notifyListeners();
    try {
      _order = (await aksi()).lengkapiDari(_order);
      HapticFeedback.lightImpact();
      return true;
    } catch (e) {
      _galat = pesanError(e);
      return false;
    } finally {
      _memproses = false;
      notifyListeners();
    }
  }

  // ---- Posisi mitra -------------------------------------------------------

  void _mulaiKirimPosisi() {
    _kirim?.cancel();
    _kirimPosisiGps();
    _kirim = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _kirimPosisiGps(),
    );
  }

  Future<void> _kirimPosisiGps() async {
    if (_posisiDariSimulasi) return;
    try {
      final p = await _lokasi.posisiSaatIni();
      if (_posisiDariSimulasi || _dibuang) return;
      _posisi = p;
      notifyListeners();
      await _pesanan.kirimPosisi(_order.id, _partnerId, p);
    } catch (_) {
      // GPS di dalam ruangan bisa gagal; tombol simulasi tersedia untuk demo.
    }
  }

  void _hentikanKirim() {
    _kirim?.cancel();
    _kirim = null;
    _simulasi?.cancel();
    _simulasi = null;
    _posisiDariSimulasi = false;
  }

  /// Alat demo (kShowDemoTools): titik mitra bergerak lurus ke titik tujuan
  /// dalam 30 langkah, 1 detik per langkah.
  void mulaiSimulasi() {
    if (!bergerak || sedangSimulasi) return;
    final tujuan = _order.titikDituju;
    final awal = _posisiAwalSimulasi(tujuan);
    _langkahSimulasi = 0;
    _posisiDariSimulasi = true;
    _simulasi = Timer.periodic(const Duration(seconds: 1), (t) {
      _langkahSimulasi++;
      final f = _langkahSimulasi / jumlahLangkahSimulasi;
      final titik = LatLng(
        awal.latitude + (tujuan.latitude - awal.latitude) * f,
        awal.longitude + (tujuan.longitude - awal.longitude) * f,
      );
      _posisi = titik;
      _pesanan.kirimPosisi(_order.id, _partnerId, titik).catchError((_) {});
      if (_langkahSimulasi >= jumlahLangkahSimulasi) {
        t.cancel();
        _simulasi = null;
      }
      notifyListeners();
    });
    notifyListeners();
  }

  /// Posisi mitra sekarang, atau 1,5 km dari pelanggan bila GPS kosong /
  /// terlalu dekat (mis. dua emulator di titik yang sama).
  LatLng _posisiAwalSimulasi(LatLng tujuan) {
    final p = _posisi;
    const jarak = Distance();
    if (p != null && jarak.as(LengthUnit.Meter, p, tujuan) > 300) return p;
    const km = 1.5;
    final arah = math.Random().nextDouble() * 2 * math.pi;
    return LatLng(
      tujuan.latitude + (km / 111) * math.cos(arah),
      tujuan.longitude +
          (km / (111 * math.cos(tujuan.latitude * math.pi / 180))) *
              math.sin(arah),
    );
  }

  @override
  void notifyListeners() {
    if (!_dibuang) super.notifyListeners();
  }

  @override
  void dispose() {
    _dibuang = true;
    _sub.cancel();
    _hentikanKirim();
    super.dispose();
  }
}
