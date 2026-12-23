// Field privat diisi dari parameter bernama publik (bukan this._x).
// ignore_for_file: prefer_initializing_formals

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../core/pesan_error.dart';
import '../models/dealer.dart';
import '../models/vehicle.dart';
import '../services/dealer_service.dart';

/// Pilihan tanggal dan jam di satu dealer. Dipakai sendiri oleh Ubah Jadwal,
/// dan menjadi dasar [DealerProvider] untuk booking baru.
class JadwalDealerProvider extends ChangeNotifier {
  JadwalDealerProvider(this.layanan, {this.dealerId});

  static const _jumlahHari = 7;

  /// Slot terakhir pukul 15.00 dan paling lambat dipesan 1 jam sebelumnya,
  /// jadi lewat pukul 14.00 hari ini tidak ditawarkan lagi.
  static const _batasHariIni = 14;

  @protected
  final DealerService layanan;

  @protected
  String? dealerId;

  DateTime? _tanggal;
  List<SlotDealer> _slot = const [];
  SlotDealer? _dipilih;
  bool _memuatSlot = false;
  String? _galatSlot;
  bool _dibuang = false;
  int _nomor = 0;

  DateTime? get tanggal => _tanggal;
  List<SlotDealer> get slot => _slot;
  bool get memuatSlot => _memuatSlot;
  String? get galatSlot => _galatSlot;
  DateTime? get jadwal => _dipilih?.mulai;

  /// Tujuh hari ke depan menurut WIB.
  List<DateTime> get daftarTanggal {
    final n = keWib(clock.now());
    final mulai = n.hour < _batasHariIni ? 0 : 1;
    return [
      for (var i = mulai; i < mulai + _jumlahHari; i++)
        DateTime(n.year, n.month, n.day + i),
    ];
  }

  void pilihTanggal(DateTime tanggal) {
    _tanggal = tanggal;
    _dipilih = null;
    muatSlot();
  }

  void pilihSlot(SlotDealer slot) {
    if (slot.penuh) return;
    _dipilih = slot;
    beriTahu();
  }

  /// Memuat ulang jam. Pilihan yang ternyata sudah penuh dilepas.
  Future<void> muatSlot() async {
    final dealer = dealerId, tanggal = _tanggal;
    if (dealer == null || tanggal == null) return;
    final nomor = ++_nomor;
    _memuatSlot = true;
    _galatSlot = null;
    beriTahu();
    try {
      final hasil = await layanan.slot(dealer, tanggal);
      if (nomor != _nomor) return; // tanggal sudah diganti lagi
      _slot = hasil;
      _dipilih = hasil
          .where((s) => !s.penuh && s.mulai == _dipilih?.mulai)
          .firstOrNull;
    } catch (e) {
      if (nomor != _nomor) return;
      _slot = const [];
      _dipilih = null;
      _galatSlot = pesanError(e);
    }
    _memuatSlot = false;
    beriTahu();
  }

  @protected
  void gantiDealer(String id, DateTime? tanggalAwal) {
    if (id == dealerId) return;
    dealerId = id;
    _slot = const [];
    _dipilih = null;
    _tanggal ??= tanggalAwal;
    muatSlot();
  }

  @protected
  void beriTahu() {
    if (!_dibuang) notifyListeners();
  }

  @override
  void dispose() {
    _dibuang = true;
    super.dispose();
  }
}

/// Isian layar 42 → 43. Satu provider untuk keduanya, jadi tombol kembali
/// tidak menghapus isian.
class DealerProvider extends JadwalDealerProvider {
  DealerProvider(
    super.layanan, {
    required this.kendaraan,
    required LatLng lokasi,
    String? alamat,
  }) : _lokasi = lokasi,
       _alamat = alamat;

  final Vehicle kendaraan;
  LatLng _lokasi;
  String? _alamat;

  bool _memuat = true;
  String? _galat;
  List<Dealer> _dealer = const [];
  ModeDealer? _saringan;
  Dealer? _dipilihDealer;
  ModeDealer _mode = ModeDealer.diDealer;
  late bool _gratis = kendaraan.sisaServisGratis > 0;
  String catatan = '';

  bool _mengirim = false;
  String? _galatKirim;

  LatLng get lokasi => _lokasi;
  String? get alamat => _alamat;
  bool get memuat => _memuat;
  String? get galat => _galat;
  bool get adaDealer => _dealer.isNotEmpty;
  ModeDealer? get saringan => _saringan;
  Dealer? get dealer => _dipilihDealer;
  ModeDealer get mode => _mode;
  bool get gratis => _gratis;
  bool get punyaJatah => kendaraan.sisaServisGratis > 0;
  bool get mengirim => _mengirim;
  String? get galatKirim => _galatKirim;

  /// Semua dealer menerima kendaraan di tempat; sebagian juga ke rumah.
  List<Dealer> get daftar => _saringan == ModeDealer.keRumah
      ? _dealer.where((d) => d.bisaKeRumah).toList()
      : _dealer;

  int get biayaJasa => _gratis ? 0 : _dipilihDealer?.hargaReguler ?? 0;
  int get biayaKunjungan =>
      _mode == ModeDealer.keRumah ? _dipilihDealer?.biayaKunjungan ?? 0 : 0;
  int get total =>
      biayaJasa + biayaKunjungan + (_dipilihDealer?.estimasiSukuCadang ?? 0);

  Future<void> muat() async {
    if (!_memuat || _galat != null) {
      _memuat = true;
      _galat = null;
      beriTahu();
    }
    try {
      _dealer = await layanan.terdekat(kendaraan.id, _lokasi);
    } catch (e) {
      _galat = pesanError(e);
    }
    _memuat = false;
    beriTahu();
  }

  void saring(ModeDealer? mode) {
    _saringan = mode;
    beriTahu();
  }

  void pilihDealer(Dealer dealer) {
    _dipilihDealer = dealer;
    _galatKirim = null;
    if (_saringan != null) _mode = _saringan!;
    if (!dealer.bisaKeRumah) _mode = ModeDealer.diDealer;
    final slot = dealer.slotTerdekat;
    final awal = slot == null ? null : keWib(slot);
    gantiDealer(
      dealer.id,
      awal == null ? null : DateTime(awal.year, awal.month, awal.day),
    );
    beriTahu();
  }

  void pilihMode(ModeDealer mode) {
    _mode = mode;
    beriTahu();
  }

  void pilihPaket({required bool gratis}) {
    _gratis = gratis;
    beriTahu();
  }

  void ubahLokasi(LatLng titik, {String? alamat}) {
    _lokasi = titik;
    _alamat = alamat;
    beriTahu();
  }

  /// Mengirim booking. Null bila gagal; pesannya di [galatKirim].
  Future<BookingDealer?> kirim() async {
    final d = _dipilihDealer, j = jadwal;
    if (d == null || j == null || _mengirim) return null;
    _mengirim = true;
    _galatKirim = null;
    beriTahu();
    try {
      final teks = catatan.trim();
      return await layanan.buat(
        PermintaanDealer(
          dealer: d,
          kendaraan: kendaraan,
          mode: _mode,
          gratis: _gratis,
          jadwal: j,
          lokasi: _lokasi,
          alamat: _alamat,
          catatan: teks.isEmpty ? null : teks,
        ),
      );
    } catch (e) {
      _galatKirim = pesanError(e);
      await muatSlot(); // jamnya mungkin baru saja diambil orang lain
      return null;
    } finally {
      _mengirim = false;
      beriTahu();
    }
  }
}
