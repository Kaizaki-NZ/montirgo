// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants.dart';
import '../core/format.dart';
import '../core/geo.dart';
import '../core/pesan_error.dart';
import '../models/order.dart';
import '../models/profile.dart';
import '../services/location_service.dart';
import '../services/mitra_service.dart';
import '../services/notification_service.dart';
import '../services/order_service.dart';

/// Satu order masuk di Beranda Mitra, dengan jarak dari posisi mitra dan
/// batas waktu menjawab (30 detik sejak muncul).
class OrderMasuk {
  const OrderMasuk({required this.order, required this.batas, this.jarakKm});

  final Order order;
  final DateTime batas;

  /// Estimasi jarak jalan (Haversine × 1,3). Null bila posisi mitra belum ada.
  final double? jarakKm;

  Duration get sisa {
    final s = batas.difference(clock.now());
    return s.isNegative ? Duration.zero : s;
  }
}

/// Beranda Mitra (8 / 27): toggle Siap Terima Order, order masuk realtime,
/// dan order yang sedang ditangani.
class MitraProvider extends ChangeNotifier {
  MitraProvider({
    required OrderService pesanan,
    required MitraService mitra,
    required LocationService lokasi,
    required NotificationService notifikasi,
    required Profile profil,
  }) : _pesanan = pesanan,
       _mitra = mitra,
       _lokasi = lokasi,
       _notifikasi = notifikasi,
       _profil = profil,
       _online = profil.isOnline;

  final OrderService _pesanan;
  final MitraService _mitra;
  final LocationService _lokasi;
  final NotificationService _notifikasi;
  Profile _profil;

  bool _online;
  bool _mengubahOnline = false;
  bool _memuat = true;
  String? _galat;
  LatLng? _posisi;
  Set<String>? _layanan;
  List<Order> _terbuka = const [];
  final _pertamaTerlihat = <String, DateTime>{};
  final _ditolak = <String>{};
  List<Order> _permintaan = const [];
  final _permintaanDiberitahu = <String>{};
  Order? _aktif;
  List<Order> _terjadwal = const [];
  String? _menerimaId;

  bool _dibuang = false;
  StreamSubscription<void>? _subPerubahan;
  Timer? _muatBerkala;
  Timer? _presence;
  Timer? _detik;
  Timer? _jeda;

  bool get online => _online;
  bool get mengubahOnline => _mengubahOnline;
  bool get memuat => _memuat;
  String? get galat => _galat;
  LatLng? get posisi => _posisi;

  /// Order yang sedang dikerjakan sekarang. Servis Berkala yang baru
  /// terjadwal ada di [terjadwal], supaya tidak menutupi order masuk.
  Order? get aktif => _aktif;

  /// Servis Berkala yang sudah diterima dan menunggu harinya, terdekat dulu.
  List<Order> get terjadwal => _terjadwal;

  /// Permintaan Servis Berkala dari pelanggan yang memilih mitra ini.
  List<Order> get permintaanServis {
    final sekarang = clock.now();
    return [
      for (final o in _permintaan)
        if (!_ditolak.contains(o.id) && !o.kedaluwarsa(sekarang)) o,
    ];
  }

  String? get menerimaId => _menerimaId;
  Profile get profil => _profil;

  /// Order masuk yang cocok dengan mitra ini dan belum habis waktunya.
  List<OrderMasuk> get orderMasuk {
    final sekarang = clock.now();
    final hasil = <OrderMasuk>[];
    for (final o in _terbuka) {
      final terlihat = _pertamaTerlihat[o.id];
      if (terlihat == null || !_bolehTampil(o)) continue;

      var batas = terlihat.add(kHitungMundurOrderMasuk);
      final habisDiServer = o.searchExpiresAt;
      if (habisDiServer != null && habisDiServer.isBefore(batas)) {
        batas = habisDiServer;
      }
      if (!batas.isAfter(sekarang)) continue;
      hasil.add(OrderMasuk(order: o, batas: batas, jarakKm: _jarakKe(o)));
    }
    return hasil;
  }

  /// Belum ditolak, cocok, dan di dalam radius layanan mitra.
  bool _bolehTampil(Order o) {
    if (_ditolak.contains(o.id) || !_cocok(o)) return false;
    final jarak = _jarakKe(o);
    return jarak == null || jarak <= _profil.serviceRadiusKm;
  }

  /// Mulai hitung mundur 30 detik dan beri tahu mitra untuk order yang baru
  /// pertama kali boleh tampil. Order di luar radius belum dihitung, supaya
  /// waktunya masih utuh saat mitra sudah dekat.
  void _tandaiOrderBaru() {
    final sekarang = clock.now();
    for (final o in _terbuka) {
      if (_pertamaTerlihat.containsKey(o.id) || !_bolehTampil(o)) continue;
      _pertamaTerlihat[o.id] = sekarang;
      final masuk = orderMasuk.where((m) => m.order.id == o.id).firstOrNull;
      if (masuk != null) _beriTahuOrderBaru(masuk);
    }
  }

  /// Jenis kendaraan dan layanan termasuk yang dikerjakan mitra
  /// (desain teknis 2.2). RLS sudah menyaring tipe mitra & status online.
  bool _cocok(Order o) {
    final jenis = o.jenisKendaraan;
    if (jenis != null && !_profil.vehicleTypes.contains(jenis)) return false;
    final layanan = _layanan;
    if (layanan != null && layanan.isNotEmpty) {
      return layanan.contains(o.packageId);
    }
    return true;
  }

  double? _jarakKe(Order o) {
    final p = _posisi;
    if (p == null) return null;
    return estimasiJarakJalanKm(
      p.latitude,
      p.longitude,
      o.pickupLat,
      o.pickupLng,
    );
  }

  Future<void> mulai() async {
    _memuat = true;
    try {
      final hasil = await Future.wait([
        _mitra.layananSaya(_profil.id).catchError((_) => <String>{}),
        _pesanan.aktifMitra(_profil.id),
      ]);
      _layanan = hasil[0] as Set<String>;
      _pasangAktif(hasil[1] as List<Order>);
      _galat = null;
    } catch (e) {
      _galat = pesanError(e);
    } finally {
      _memuat = false;
      notifyListeners();
    }
    if (_dibuang) return;
    // Permintaan Servis Berkala dipantau juga saat offline: pelanggan sudah
    // memilih mitra ini dan menunggu jawabannya.
    _subPerubahan = _pesanan.perubahanOrder().listen(
      (_) => _muatTerbukaNanti(),
      onError: (_) {},
    );
    // Cadangan bila realtime putus: muat ulang berkala.
    _muatBerkala = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _muatOrderMasuk(),
    );
    unawaited(_muatPermintaan());
    await _perbaruiPosisi();
    if (_online && !_dibuang) _hidupkanPemantauan();
  }

  void _pasangAktif(List<Order> daftar) {
    _aktif = daftar.where((o) => !o.menungguJadwal).firstOrNull;
    _terjadwal = daftar.where((o) => o.menungguJadwal).toList()
      ..sort(
        (a, b) => (a.scheduledAt ?? a.createdAt).compareTo(
          b.scheduledAt ?? b.createdAt,
        ),
      );
  }

  /// Layanan & Tarif (41) baru disimpan: saringan order masuk langsung ikut.
  void perbaruiLayanan(Profile profil, Set<String> layanan) {
    _profil = profil;
    _layanan = layanan;
    _tandaiOrderBaru();
    notifyListeners();
  }

  Future<void> _perbaruiPosisi() async {
    try {
      _posisi = await _lokasi.posisiSaatIni();
      _tandaiOrderBaru(); // posisi baru bisa memasukkan order ke radius
      notifyListeners();
      if (_online) await _mitra.kirimPresence(_profil.id, _posisi!);
    } catch (_) {
      // Tanpa GPS order tetap tampil, hanya tanpa jarak.
    }
  }

  /// Toggle "Siap Terima Order". Database menolak bila belum verified.
  Future<void> aturOnline(bool nilai) async {
    _mengubahOnline = true;
    _galat = null;
    notifyListeners();
    try {
      await _mitra.aturOnline(_profil.id, online: nilai);
      _online = nilai;
      if (nilai) {
        unawaited(_notifikasi.mintaIzin());
        _hidupkanPemantauan();
        unawaited(_perbaruiPosisi());
      } else {
        _matikanPemantauan();
        _terbuka = const [];
      }
    } catch (e) {
      _galat = pesanError(e);
    } finally {
      _mengubahOnline = false;
      notifyListeners();
    }
  }

  void _hidupkanPemantauan() {
    _matikanPemantauan();
    _presence = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _perbaruiPosisi(),
    );
    _detik = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_terbuka.isNotEmpty) notifyListeners(); // hitung mundur kartu
    });
    _muatTerbuka();
  }

  void _matikanPemantauan() {
    _presence?.cancel();
    _detik?.cancel();
  }

  /// Beberapa perubahan beruntun cukup dimuat sekali.
  void _muatTerbukaNanti() {
    _jeda?.cancel();
    _jeda = Timer(const Duration(milliseconds: 400), _muatOrderMasuk);
  }

  Future<void> _muatOrderMasuk() =>
      Future.wait([_muatTerbuka(), _muatPermintaan(), _muatAktif()]);

  /// Order yang sudah diterima bisa berubah dari sisi pelanggan, mis. jadwal
  /// servis dibatalkan saat mitra di Beranda.
  Future<void> _muatAktif() async {
    try {
      final lama = _terjadwal;
      final daftar = await _pesanan.aktifMitra(_profil.id);
      if (_dibuang) return;
      _pasangAktif(daftar);
      notifyListeners();
      final idAktif = {for (final o in daftar) o.id};
      for (final o in lama.where((o) => !idAktif.contains(o.id))) {
        await _beriTahuBilaDibatalkan(o);
      }
    } catch (_) {}
  }

  Future<void> _beriTahuBilaDibatalkan(Order lama) async {
    final o = await _pesanan.ambil(lama.id);
    if (o.cancelReason != CancelReason.customer) return;
    final jadwal = lama.scheduledAt;
    await _notifikasi.tampilkan(
      id: o.id.hashCode,
      judul: 'Servis dibatalkan pelanggan',
      isi: [
        lama.judul,
        if (jadwal != null) formatJadwal(jadwal),
        ?o.cancelNote,
      ].join(' • '),
    );
  }

  Future<void> _muatPermintaan() async {
    try {
      final daftar = await _pesanan.permintaanServis(_profil.id);
      if (_dibuang) return;
      _permintaan = daftar;
      for (final o in permintaanServis) {
        if (_permintaanDiberitahu.add(o.id)) _beriTahuPermintaan(o);
      }
      notifyListeners();
    } catch (_) {}
  }

  void _beriTahuPermintaan(Order o) {
    HapticFeedback.mediumImpact();
    final jadwal = o.scheduledAt;
    _notifikasi.tampilkan(
      id: o.id.hashCode,
      judul: 'Permintaan ${o.serviceType.label}',
      isi: [
        o.judul,
        if (jadwal != null) formatJadwal(jadwal),
        'jawab dalam 2 jam',
      ].join(' • '),
    );
  }

  Future<void> _muatTerbuka() async {
    if (!_online) return;
    try {
      _terbuka = await _pesanan.orderTerbuka();
      if (_dibuang) return;
      _tandaiOrderBaru();
      notifyListeners();
    } catch (_) {}
  }

  void _beriTahuOrderBaru(OrderMasuk m) {
    HapticFeedback.mediumImpact();
    final jarak = m.jarakKm == null ? '' : ' • ${formatJarak(m.jarakKm!)}';
    final pendapatan = m.order.estimasiPendapatanMitra;
    _notifikasi.tampilkan(
      id: m.order.id.hashCode,
      judul: 'Order ${m.order.serviceType.label} masuk',
      isi:
          '${m.order.judul}$jarak'
          '${pendapatan == null ? '' : ' • pendapatan ${formatRupiah(pendapatan)}'}',
    );
  }

  /// Tolak = sembunyikan dari daftar mitra ini saja (order tetap mencari).
  void tolak(String orderId) {
    _ditolak.add(orderId);
    notifyListeners();
  }

  /// Menolak permintaan Servis Berkala: pelanggan langsung diberi tahu supaya
  /// memilih mitra lain. Mengembalikan pesan error, atau null bila berhasil.
  Future<String?> tolakServis(Order order, String alasan) async {
    _menerimaId = order.id;
    notifyListeners();
    try {
      await _pesanan.batalkan(order.id, catatan: alasan);
      _ditolak.add(order.id);
      return null;
    } catch (e) {
      unawaited(_muatPermintaan());
      return pesanError(e);
    } finally {
      _menerimaId = null;
      notifyListeners();
    }
  }

  /// RPC accept_order. Mengembalikan pesan error, atau null bila berhasil.
  Future<String?> terima(Order order) async {
    _menerimaId = order.id;
    notifyListeners();
    try {
      final diterima = await _pesanan.terima(order.id);
      if (diterima.menungguJadwal) {
        _pasangAktif([?_aktif, ..._terjadwal, diterima]);
      } else {
        _aktif = diterima;
      }
      _ditolak.add(order.id);
      HapticFeedback.mediumImpact();
      return null;
    } catch (e) {
      _ditolak.add(order.id);
      return pesanError(e);
    } finally {
      _menerimaId = null;
      notifyListeners();
    }
  }

  /// Dipanggil setelah kembali dari Order Aktif (selesai / dibatalkan).
  Future<void> segarkanAktif() async {
    try {
      _pasangAktif(await _pesanan.aktifMitra(_profil.id));
    } catch (_) {}
    if (_dibuang) return;
    notifyListeners();
    unawaited(_muatOrderMasuk());
  }

  @override
  void dispose() {
    _dibuang = true;
    _matikanPemantauan();
    _subPerubahan?.cancel();
    _muatBerkala?.cancel();
    _jeda?.cancel();
    super.dispose();
  }
}
