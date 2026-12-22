import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../core/pesan_error.dart';
import '../models/pengajuan_mitra.dart';
import '../models/profile.dart';
import '../services/notification_service.dart';
import '../services/pendaftaran_service.dart';
import 'auth_provider.dart';

/// Pendaftaran mitra yang sedang login: isian, foto, kuis, dan status.
/// Dipasang di atas MaterialApp karena dipakai beberapa layar bertumpuk.
class PendaftaranProvider extends ChangeNotifier {
  PendaftaranProvider(this._layanan, this._auth, this._notifikasi) {
    // Keputusan admin saat aplikasi di latar tidak selalu sampai lewat
    // realtime, jadi dicek lagi saat aplikasi dibuka.
    _siklus = AppLifecycleListener(
      onResume: () {
        if (_akun != null) muat();
      },
    );
  }

  final PendaftaranService _layanan;
  final AuthProvider _auth;
  final NotificationService _notifikasi;
  late final AppLifecycleListener _siklus;

  String? _akun;
  StreamSubscription<void>? _sub;
  PengajuanMitra? _pengajuan;
  Future<void>? _muatan; // muatan yang sedang berjalan
  bool _ulangi = false;
  bool _pernahMuat = false;
  String? _galat;
  final _mengunggah = <SlotFoto>{};
  final _pratinjau = <SlotFoto, ImageProvider>{};
  bool _dibuang = false;

  PengajuanMitra? get pengajuan => _pengajuan;
  bool get memuatAwal => !_pernahMuat && _galat == null;
  bool get sudahMuat => _pernahMuat;
  String? get galat => _galat;
  Profile? get profil => _auth.profile;
  PartnerType get tipe => profil?.partnerType ?? PartnerType.montir;
  VerificationStatus get status =>
      profil?.verificationStatus ?? VerificationStatus.draft;

  bool sedangMengunggah(SlotFoto s) => _mengunggah.contains(s);
  bool get adaUnggahan => _mengunggah.isNotEmpty;

  /// Foto yang baru diunggah dari HP ini. Foto lama tidak diunduh lagi.
  ImageProvider? pratinjau(SlotFoto s) => _pratinjau[s];

  /// Akun berganti. Hanya mitra yang belum terverifikasi yang dipantau.
  /// Dipanggil saat build, jadi tanpa notifyListeners.
  void gantiAkun(Profile? profil) {
    final perlu =
        profil != null &&
        profil.role == UserRole.partner &&
        !profil.isVerifiedPartner;
    final akun = perlu ? profil.id : null;
    if (akun == _akun) return;
    _akun = akun;
    _sub?.cancel();
    _sub = null;
    // Baru saja disetujui: data tetap dipakai layar Status yang terbuka.
    if (akun == null && _pengajuan?.userId == profil?.id) return;
    _pengajuan = null;
    _pernahMuat = false;
    _galat = null;
    _pratinjau.clear();
    if (akun == null) return;
    _sub = _layanan.perubahan(akun).listen((_) => muat(), onError: (_) {});
    muat();
  }

  /// Memuat pengajuan dan status terbaru, dan memberi tahu bila admin sudah
  /// memutuskan.
  Future<void> muat() {
    final berjalan = _muatan;
    if (berjalan != null) {
      _ulangi = true; // ada perubahan selagi memuat
      return berjalan;
    }
    return _muatan = _muatSampaiTerbaru().whenComplete(() => _muatan = null);
  }

  Future<void> _muatSampaiTerbaru() async {
    do {
      _ulangi = false;
      await _muatSekali();
    } while (_ulangi && !_dibuang);
  }

  Future<void> _muatSekali() async {
    final akun = _akun;
    if (akun == null || _dibuang) return;
    final sebelum = status;
    try {
      final baru = await _layanan.ambil(akun);
      if (_dibuang || akun != _akun) return;
      _pengajuan = baru;
      _pernahMuat = true;
      _galat = null;
      await _auth.segarkanProfil();
      if (sebelum == VerificationStatus.pendingVerification) _beriTahu(status);
    } catch (e) {
      _galat = pesanError(e);
    } finally {
      if (!_dibuang) notifyListeners();
    }
  }

  void _beriTahu(VerificationStatus baru) {
    final (String, String)? pesan = switch (baru) {
      VerificationStatus.verified => (
        'Akunmu sudah terverifikasi',
        'Nyalakan Siap Terima Order di Beranda untuk mulai bekerja.',
      ),
      VerificationStatus.needsRevision => (
        'Pengajuan perlu diperbaiki',
        _pengajuan?.catatanAdmin ?? 'Buka aplikasi untuk melihat catatannya.',
      ),
      VerificationStatus.rejected => (
        'Pengajuan belum disetujui',
        'Buka Status Pengajuan untuk melihat alasannya.',
      ),
      _ => null,
    };
    if (pesan == null) return;
    _notifikasi.tampilkan(
      id: 'verifikasi'.hashCode,
      judul: pesan.$1,
      isi: pesan.$2,
    );
  }

  /// Menjalankan [aksi] lalu memuat ulang. Mengembalikan pesan error, atau
  /// null bila berhasil.
  Future<String?> _jalankan(Future<void> Function() aksi) async {
    try {
      await aksi();
    } catch (e) {
      return pesanError(e);
    }
    await muat();
    return null;
  }

  Future<String?> simpan(IsianPengajuan isian) =>
      _jalankan(() => _layanan.simpan(isian));

  Future<String?> unggah(SlotFoto slot, Uint8List foto) async {
    final akun = _akun;
    if (akun == null || !_mengunggah.add(slot)) return null;
    notifyListeners();
    final galat = await _jalankan(() => _layanan.unggah(akun, slot, foto));
    _mengunggah.remove(slot);
    if (galat == null) _pratinjau[slot] = MemoryImage(foto);
    if (!_dibuang) notifyListeners();
    return galat;
  }

  /// Melempar error bila kuis belum boleh dimulai; layar yang menampilkannya.
  Future<SesiKuis> mulaiKuis() => _layanan.mulaiKuis();

  /// Menilai kuis. Bila lulus, pengajuan langsung dikirim ke admin;
  /// [galatKirim] diisi bila pengirimannya gagal.
  Future<(HasilKuis, String?)> kirimKuis(String id, List<int?> jawaban) async {
    final hasil = await _layanan.kirimKuis(id, jawaban);
    final galatKirim = hasil.lulus ? await kirimPengajuan() : null;
    // Pengiriman yang berhasil sudah memuat ulang.
    if (!hasil.lulus || galatKirim != null) await muat();
    return (hasil, galatKirim);
  }

  Future<String?> kirimPengajuan() async {
    // Hasil verifikasi datang sebagai notifikasi.
    unawaited(_notifikasi.mintaIzin());
    return _jalankan(_layanan.kirimPengajuan);
  }

  Future<String?> daftarUlang() => _jalankan(_layanan.daftarUlang);

  /// Alat demo. Juga dipakai setelah akun disetujui, saat pengajuannya tidak
  /// lagi dipantau.
  Future<String?> ulangiDemo() async {
    final akun = profil?.id;
    if (akun == null) return null;
    try {
      final p = _pengajuan ?? await _layanan.ambil(akun);
      if (p == null) return 'Akun ini tidak punya pengajuan.';
      await _layanan.ulangiDemo(p);
      _pratinjau.clear();
      await _auth.segarkanProfil();
    } catch (e) {
      return pesanError(e);
    }
    await muat();
    return null;
  }

  @override
  void dispose() {
    _dibuang = true;
    _siklus.dispose();
    _sub?.cancel();
    super.dispose();
  }
}
