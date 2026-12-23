// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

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
import 'order_aktif_mitra_provider.dart';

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
  String? _galatMuat;
  IzinLokasi? _izin;
  LatLng? _posisi;
  Set<String>? _layanan;
  List<Order> _terbuka = const [];
  final _pertamaTerlihat = <String, DateTime>{};
  final _ditolak = <String>{};
  List<Order> _permintaan = const [];
  final _permintaanDiberitahu = <String>{};
  final _kabarBatal = <String>{};
  Order? _aktif;
  List<Order> _terjadwal = const [];
  String? _menerimaId;

  bool _dibuang = false;

  /// Pengurus tiap order yang ditangani. Hidup di sini, bukan di layar Order
  /// Aktif, supaya posisi tetap terkirim dan pembatalan pelanggan tetap
  /// dikabarkan saat mitra kembali ke Beranda.
  final _pengurus = <String, OrderAktifMitraProvider>{};
  final _layarTerbuka = <String>{};

  /// Id order yang sedang dikerjakan (bukan yang baru terjadwal).
  Set<String> _dikerjakan = const {};

  AppLifecycleListener? _siklus;
  StreamSubscription<void>? _subPerubahan;
  Timer? _muatBerkala;
  Timer? _presence;
  Timer? _detik;
  Timer? _jeda;

  bool get online => _online;
  bool get mengubahOnline => _mengubahOnline;
  bool get memuat => _memuat;
  String? get galat => _galat ?? _galatMuat;

  /// Izin atau GPS belum siap: jarak ke pelanggan tidak bisa dihitung.
  bool get butuhLokasi => _izin != null && _izin != IzinLokasi.diizinkan;
  IzinLokasi? get izinLokasi => _izin;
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
    if (_aktif != null) return const []; // selesaikan yang sekarang dulu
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
    if (_ditolak.contains(o.id) || butuhLokasi || !_cocok(o)) return false;
    final jarak = _jarakKe(o);
    return jarak == null || jarak <= _profil.serviceRadiusKm;
  }

  /// Mulai hitung mundur 30 detik dan beri tahu mitra untuk order yang baru
  /// pertama kali boleh tampil. Order di luar radius belum dihitung, supaya
  /// waktunya masih utuh saat mitra sudah dekat.
  void _tandaiOrderBaru() {
    if (_aktif != null) return;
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
    if (layanan == null) return false; // belum termuat, dicoba lagi berkala
    return layanan.isEmpty || layanan.contains(o.packageId);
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
      final daftar = _pesanan.aktifMitra(_profil.id);
      await Future.wait([_muatLayanan().catchError((_) {}), daftar]);
      if (_dibuang) return;
      _pasangAktif(await daftar);
    } catch (e) {
      _galatMuat = pesanError(e);
    } finally {
      _memuat = false;
      notifyListeners();
    }
    if (_dibuang) return;
    _siklus = AppLifecycleListener(
      onResume: () {
        // Mungkin baru kembali dari Pengaturan HP, atau lama di latar.
        unawaited(_perbaruiPosisi());
        unawaited(_muatOrderMasuk());
      },
    );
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
    if (_online) {
      await _mintaIzinLokasi();
      // Masih online dari sebelumnya, jadi tombol online tidak ditekan lagi.
      unawaited(_notifikasi.mintaIzin());
    }
    await _perbaruiPosisi();
    if (_online && !_dibuang) _hidupkanPemantauan();
  }

  Future<void> _muatLayanan() async {
    _layanan = await _mitra.layananSaya(_profil.id);
  }

  void _pasangAktif(List<Order> daftar) {
    _bagi(daftar);
    for (final o in daftar) {
      if (_dikerjakan.contains(o.id)) _urus(o).sinkron(o);
    }
    _rapikan();
  }

  void _bagi(List<Order> daftar) {
    final dikerjakan = daftar.where((o) => !o.menungguJadwal);
    _dikerjakan = {for (final o in dikerjakan) o.id};
    _aktif = dikerjakan.firstOrNull;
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

  OrderAktifMitraProvider _urus(Order o) {
    final ada = _pengurus[o.id];
    if (ada != null) return ada;
    final baru = OrderAktifMitraProvider(
      pesanan: _pesanan,
      lokasi: _lokasi,
      notifikasi: _notifikasi,
      order: o,
      partnerId: _profil.id,
      posisiAwal: _posisi,
    );
    baru.addListener(() => _pengurusBerubah(baru));
    return _pengurus[o.id] = baru;
  }

  /// Dipakai layar Order Aktif; pasangannya [tutupOrder] saat layar ditutup.
  OrderAktifMitraProvider bukaOrder(Order o) {
    _layarTerbuka.add(o.id);
    return _urus(o);
  }

  void tutupOrder(String id) {
    if (_dibuang) return;
    _layarTerbuka.remove(id);
    _rapikan();
  }

  /// Membuang pengurus order yang sudah lewat dan layarnya sudah ditutup.
  void _rapikan() {
    _pengurus.removeWhere((id, om) {
      if (_dikerjakan.contains(id) || _layarTerbuka.contains(id)) return false;
      om.dispose();
      return true;
    });
  }

  /// Status berubah di layar Order Aktif atau lewat realtime: Beranda ikut.
  void _pengurusBerubah(OrderAktifMitraProvider om) {
    final o = om.order;
    final semua = [?_aktif, ..._terjadwal];
    final lama = semua.where((x) => x.id == o.id).firstOrNull;
    if (lama == null || lama.status == o.status) return;
    // Pengurus tidak boleh dibuang di tengah notifikasinya sendiri, jadi
    // cukup dibagi ulang; sisanya dirapikan saat daftar dimuat ulang.
    _bagi([
      if (o.status.ditangani) o,
      for (final x in semua)
        if (x.id != o.id) x,
    ]);
    notifyListeners();
    _muatTerbukaNanti();
  }

  Future<void> _mintaIzinLokasi() async {
    try {
      _izin = await _lokasi.cekIzin();
      if (_izin == IzinLokasi.belumDiizinkan) _izin = await _lokasi.mintaIzin();
    } catch (_) {}
  }

  /// Tombol pada kartu "Lokasimu belum aktif".
  Future<void> aturLokasi() async {
    switch (_izin) {
      case IzinLokasi.gpsMati:
        await _lokasi.bukaPengaturanLokasi();
      case IzinLokasi.ditolakPermanen:
        await _lokasi.bukaPengaturanAplikasi();
      case _:
        await _mintaIzinLokasi();
    }
    await _perbaruiPosisi();
  }

  /// Posisi sudah terkirim sejak mitra online.
  bool _posisiDikenal = false;

  Future<void> _perbaruiPosisi() async {
    try {
      _izin = await _lokasi.cekIzin();
      if (butuhLokasi) {
        _posisi = null;
        notifyListeners();
        return;
      }
      _posisi = await _lokasi.posisiSaatIni();
      _tandaiOrderBaru(); // posisi baru bisa memasukkan order ke radius
      notifyListeners();
      if (!_online) return;
      await _mitra.kirimPresence(_profil.id, _posisi!);
      // Database baru membuka order di sekitar setelah tahu posisi mitra.
      if (!_posisiDikenal) {
        _posisiDikenal = true;
        await _muatTerbuka();
      }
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
      if (nilai) await _mintaIzinLokasi();
      await _mitra.aturOnline(_profil.id, online: nilai);
      _online = nilai;
      if (nilai) {
        unawaited(_notifikasi.mintaIzin());
        _hidupkanPemantauan();
        unawaited(_perbaruiPosisi());
      } else {
        _matikanPemantauan();
        _posisiDikenal = false;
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
      final daftar = await _pesanan.aktifMitra(_profil.id);
      final idAktif = {for (final o in daftar) o.id};
      for (final o in [?_aktif, ..._terjadwal]) {
        if (idAktif.contains(o.id)) continue;
        // Baru diterima setelah daftar ini diminta: datanya sudah basi.
        if (await _masihDitangani(o)) return;
      }
      if (_dibuang) return;
      _galatMuat = null;
      _pasangAktif(daftar);
      _tandaiOrderBaru(); // order yang selesai membuka tawaran baru
      notifyListeners();
    } catch (_) {}
  }

  /// Order yang hilang dari daftar aktif. Bila dibatalkan pelanggan, mitra
  /// diberi tahu. Tanpa internet melempar error, dicoba lagi berkala.
  Future<bool> _masihDitangani(Order lama) async {
    final om = _pengurus[lama.id];
    if (om != null && !om.order.status.ditangani) return false;
    final Order kini;
    try {
      kini = await _pesanan.ambil(lama.id);
    } on PostgrestException {
      return false; // tidak boleh dibaca lagi: sudah bukan order mitra ini
    }
    if (kini.status.ditangani && kini.partnerId == _profil.id) return true;
    if (om != null) {
      om.sinkron(kini);
    } else if (_kabarBatal.add(kini.id)) {
      await _beriTahuBilaDibatalkan(lama, kini);
    }
    return false;
  }

  Future<void> _beriTahuBilaDibatalkan(Order lama, Order o) async {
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
      if (_layanan == null) await _muatLayanan();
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
        _pasangAktif([diterima, ?_aktif, ..._terjadwal]);
      }
      _ditolak.add(order.id);
      HapticFeedback.mediumImpact();
      return null;
    } catch (e) {
      if (ditolakServer(e)) {
        _ditolak.add(order.id);
      } else {
        // Internet putus: order tetap ditawarkan dengan waktu baru. Bila
        // ternyata sudah tercatat diterima, pemuatan ini menampilkannya.
        _pertamaTerlihat[order.id] = clock.now();
        unawaited(_muatOrderMasuk());
      }
      return pesanError(e);
    } finally {
      _menerimaId = null;
      notifyListeners();
    }
  }

  /// Dipanggil setelah kembali dari Order Aktif (selesai / dibatalkan).
  Future<void> segarkanAktif() async {
    await _muatAktif();
    if (_dibuang) return;
    unawaited(_muatOrderMasuk());
  }

  @override
  void notifyListeners() {
    if (!_dibuang) super.notifyListeners();
  }

  @override
  void dispose() {
    _dibuang = true;
    for (final om in _pengurus.values) {
      om.dispose();
    }
    _siklus?.dispose();
    _matikanPemantauan();
    _subPerubahan?.cancel();
    _muatBerkala?.cancel();
    _jeda?.cancel();
    super.dispose();
  }
}
