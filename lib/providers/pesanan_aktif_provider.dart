import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../services/notification_service.dart';
import '../services/order_service.dart';
import 'pemberitahu_status.dart';

/// Pesanan pelanggan yang paling perlu dilihat, untuk kartu Pesanan Aktif di
/// Beranda. Urutannya: yang sedang ditangani sekarang, lalu yang selesai
/// tetapi belum lunas, lalu Servis Berkala yang ditolak mitra (perlu pilih
/// mitra lain), lalu Servis Berkala terjadwal yang paling dekat, lalu yang
/// baru selesai dan belum diulas.
class PesananAktifProvider extends ChangeNotifier {
  PesananAktifProvider(this._layanan, this._notifikasi)
    : pemberitahu = PemberitahuStatus(_notifikasi);

  final OrderService _layanan;
  final NotificationService _notifikasi;

  /// Dipakai bersama layar Lacak supaya satu perubahan = satu notifikasi.
  final PemberitahuStatus pemberitahu;

  Order? _order;
  StreamSubscription<Order>? _sub;
  Timer? _habis;
  String? _idDipantau;
  bool _dibuang = false;
  final _kabarDitutup = <String>{};
  bool _memuat = false;
  String? _akun;

  Order? get order => _order;

  /// Pesanan yang harus diselesaikan dulu sebelum memesan Darurat. Servis
  /// Berkala yang baru terjadwal tidak menghalangi.
  Order? get penghalang {
    final o = _order;
    final menghalangi =
        o != null &&
        !o.menungguJadwal &&
        o.status != OrderStatus.cancelled &&
        !o.sudahDibayar;
    return menghalangi ? o : null;
  }

  bool get memuat => _memuat;

  /// Akun berganti atau keluar: berhenti mengikuti pesanan akun sebelumnya,
  /// supaya kabarnya tidak muncul di akun lain pada HP yang sama. Dipanggil
  /// saat build, jadi tanpa notifyListeners.
  void gantiAkun(String? akun) {
    if (akun == _akun) return;
    _akun = akun;
    _order = null;
    _pantau();
  }

  Future<void> muat() async {
    final akun = _akun;
    // Tanpa notifyListeners di sini: muat() dipanggil dari initState (saat
    // build) dan kartu tidak menampilkan keadaan memuat.
    _memuat = true;
    try {
      final berjalan = <Order>[];
      for (var o in await _layanan.daftarAktif()) {
        // Pencarian yang waktunya sudah habis (mis. aplikasi ditutup saat
        // mencari) dibatalkan otomatis tanpa biaya, supaya tidak menggantung.
        if (o.kedaluwarsa(clock.now())) {
          try {
            o = await _layanan.batalkan(o.id);
          } catch (_) {}
        }
        if (o.status.aktif) berjalan.add(o);
      }
      final sekarang = berjalan.where((o) => !o.menungguJadwal);
      final terjadwal = berjalan.where((o) => o.menungguJadwal).toList()
        ..sort(
          (a, b) => (a.scheduledAt ?? a.createdAt).compareTo(
            b.scheduledAt ?? b.createdAt,
          ),
        );
      _order =
          sekarang.firstOrNull ??
          await _layanan.belumDibayar() ??
          await _servisDitolak() ??
          terjadwal.firstOrNull ??
          await _belumDiulas();
    } catch (_) {
      // Kartu ini pelengkap: bila gagal, Beranda tetap bisa dipakai.
    } finally {
      _memuat = false;
      if (akun != _akun) _order = null; // akun berganti selagi memuat
      if (!_dibuang) {
        _pantau();
        notifyListeners();
      }
    }
  }

  /// Ajakan memberi ulasan, hanya sehari setelah selesai.
  Future<Order?> _belumDiulas() async {
    final o = await _layanan.riwayatTerakhir();
    final selesai = o?.completedAt;
    final masihBaru =
        selesai != null &&
        clock.now().difference(selesai) < const Duration(days: 1);
    return o != null && o.perluUlasan && masihBaru ? o : null;
  }

  /// Hanya bila belum ada booking servis yang lebih baru.
  Future<Order?> _servisDitolak() async {
    final o = await _layanan.servisTerbaru();
    if (o == null || _kabarDitutup.contains(o.id)) return null;
    return o.perluMitraLain(clock.now()) ? o : null;
  }

  /// Pelanggan sudah membaca kabar penolakan dan memilih kembali ke Beranda.
  void tutupKabar(Order o) {
    _kabarDitutup.add(o.id);
    muat();
  }

  /// Mengikuti pesanan di kartu secara realtime, supaya jawaban mitra (bisa
  /// sampai 2 jam untuk Servis Berkala) sampai walau layarnya sudah ditutup.
  void _pantau() {
    final o = _order;
    final id = o != null && o.status.aktif ? o.id : null;
    _aturWaktuHabis(o);
    if (id == _idDipantau) return;
    _sub?.cancel();
    _sub = null;
    _idDipantau = id;
    if (o == null || id == null) return;
    pemberitahu.catat(o);
    // Mulai sekarang ada kabar yang ditunggu pelanggan.
    unawaited(_notifikasi.mintaIzin());
    _sub = _layanan.pantau(id).listen(_terima, onError: (_) {});
  }

  /// Waktu mencari habis saat pelanggan di Beranda: [muat] menutup pesanan
  /// itu. Beri jeda supaya layar Mencari Montir, bila terbuka, lebih dulu.
  void _aturWaktuHabis(Order? o) {
    _habis?.cancel();
    final batas = o?.searchExpiresAt;
    if (batas == null || o!.status != OrderStatus.searching) return;
    final sisa = batas.difference(clock.now());
    _habis = Timer(
      sisa.isNegative
          ? const Duration(seconds: 15) // tadi gagal ditutup, coba lagi
          : sisa + const Duration(seconds: 5),
      muat,
    );
  }

  void _terima(Order masuk) {
    final lama = _order;
    if (lama == null || lama.id != masuk.id) return;
    final sama =
        lama.status == masuk.status &&
        lama.saranDerek?.jawaban == masuk.saranDerek?.jawaban &&
        lama.ajuanHarga?.jawaban == masuk.ajuanHarga?.jawaban &&
        lama.ajuanHarga?.harga == masuk.ajuanHarga?.harga;
    if (sama) return;
    pemberitahu.beriTahu(masuk.lengkapiDari(lama));
    muat(); // nama & HP mitra ikut terbaca, atau pindah ke pesanan lain
  }

  @override
  void dispose() {
    _dibuang = true;
    _habis?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  /// Dipanggil setelah pesanan dibuat / berubah tanpa perlu memuat ulang.
  void perbarui(Order order) {
    final perluDilihat =
        order.status.aktif || order.perluBayar || order.perluUlasan;
    _order = perluDilihat ? order : null;
    _pantau();
    notifyListeners();
  }
}
