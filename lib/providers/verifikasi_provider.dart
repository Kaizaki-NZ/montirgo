import 'package:flutter/foundation.dart';

import '../core/pesan_error.dart';
import '../models/pengajuan_mitra.dart';
import '../models/profile.dart';
import '../services/pendaftaran_service.dart';

/// Daftar pengajuan mitra dan keputusan admin (layar 37–38).
class VerifikasiProvider extends ChangeNotifier {
  VerifikasiProvider(this._layanan);

  final PendaftaranService _layanan;

  List<PengajuanMitra>? _semua;
  String? _galat;
  bool _dibuang = false;

  bool get memuatAwal => _semua == null && _galat == null;
  bool get adaData => _semua != null;
  String? get galat => _galat;

  /// Pengajuan berstatus [status]. Yang menunggu diurutkan dari yang paling
  /// lama masuk; yang sudah diputuskan dari yang terbaru.
  List<PengajuanMitra> daftar(VerificationStatus status) {
    final hasil = (_semua ?? const <PengajuanMitra>[])
        .where((p) => p.profil?.verificationStatus == status)
        .toList();
    if (status == VerificationStatus.pendingVerification) return hasil;
    final lama = DateTime(2000);
    return hasil
      ..sort((a, b) => (b.ditinjau ?? lama).compareTo(a.ditinjau ?? lama));
  }

  PengajuanMitra? cari(String id) =>
      _semua?.where((p) => p.id == id).firstOrNull;

  Future<void> muat() async {
    try {
      _semua = await _layanan.semuaPengajuan();
      _galat = null;
    } catch (e) {
      _galat = pesanError(e);
    }
    if (!_dibuang) notifyListeners();
  }

  /// Foto yang tidak boleh disimpan lagi setelah keputusan (UU PDP): KTP dan
  /// selfie bila disetujui, semuanya bila ditolak.
  static List<DokumenMitra> fotoHarusDihapus(
    PengajuanMitra pengajuan,
    VerificationStatus? status,
  ) => switch (status) {
    VerificationStatus.rejected => pengajuan.dokumen,
    VerificationStatus.verified => [
      for (final d in pengajuan.dokumen)
        if (d.jenis == JenisDokumen.ktp || d.jenis == JenisDokumen.selfieKtp) d,
    ],
    _ => const [],
  };

  /// Menyimpan keputusan lalu menghapus foto yang tidak diperlukan lagi.
  /// [fotoTersisa] = keputusan tersimpan, tetapi fotonya gagal dihapus.
  Future<({String? galat, bool fotoTersisa})> putuskan(
    PengajuanMitra pengajuan,
    VerificationStatus keputusan, {
    String? catatan,
    Set<String> perluUlang = const {},
  }) async {
    try {
      await _layanan.putuskan(
        pengajuan.userId,
        keputusan,
        catatan: catatan,
        perluUlang: perluUlang,
      );
    } catch (e) {
      return (galat: pesanError(e), fotoTersisa: false);
    }
    final galatHapus = await _hapus(fotoHarusDihapus(pengajuan, keputusan));
    await muat();
    return (galat: null, fotoTersisa: galatHapus != null);
  }

  /// Mencoba lagi menghapus foto yang tersisa. Null = berhasil.
  Future<String?> hapusSisaFoto(PengajuanMitra pengajuan) async {
    final galat = await _hapus(
      fotoHarusDihapus(pengajuan, pengajuan.profil?.verificationStatus),
    );
    await muat();
    return galat;
  }

  Future<String?> _hapus(List<DokumenMitra> foto) async {
    try {
      await _layanan.hapusFoto(foto);
      return null;
    } catch (e) {
      return pesanError(e);
    }
  }

  @override
  void dispose() {
    _dibuang = true;
    super.dispose();
  }
}
