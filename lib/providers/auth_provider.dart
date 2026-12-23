import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/env.dart';
import '../core/pesan_error.dart';
import '../models/profile.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';

/// Keadaan login yang dibaca AuthGate untuk memilih layar.
enum AuthStatus {
  /// Baru dibuka: mengecek sesi tersimpan & memuat profil.
  memuat,

  /// Belum login → layar Masuk.
  belumMasuk,

  /// Sudah login dan profil berhasil dimuat → beranda sesuai peran.
  masuk,

  /// Sudah login tapi profil gagal dimuat (mis. offline) → layar Coba Lagi.
  gagalMemuatProfil,
}

/// Akun demo (lihat supabase/seed.sql). Kata sandinya dari env.json, bukan dari kode.
enum AkunDemo {
  pelanggan('demo.pelanggan@montirgo.test'),
  mitra('demo.mitra@montirgo.test'),
  derek('demo.derek@montirgo.test'),
  mitraBaru('mitra.baru@montirgo.test');

  const AkunDemo(this.email);

  final String email;
}

/// Dikembalikan daftar() bila akun dibuat tapi Supabase masih mewajibkan
/// konfirmasi email. Ini bukan error, jadi layar menampilkannya sebagai info.
const String kPesanKonfirmasiEmail =
    'Akun dibuat. Buka tautan konfirmasi di email kamu, lalu masuk.';

/// Memegang status login & profil pengguna, dan menjalankan masuk/daftar/keluar.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._auth, this._profil) {
    // Supabase menyimpan sesi di HP, jadi pengguna tetap login saat aplikasi dibuka lagi.
    if (_auth.userIdSaatIni == null) {
      _status = AuthStatus.belumMasuk;
    } else {
      _muatProfil(_auth.userIdSaatIni!);
    }
    _langganan = _auth.perubahanSesi.listen(
      _saatSesiBerubah,
      onError: _saatTautanGagal,
    );
    _pemulihan = _auth.pemulihanSandi.listen((_) {
      _gantiSandi = true;
      notifyListeners();
    }, onError: (Object _) {});
  }

  final AuthService _auth;
  final ProfileService _profil;
  late final StreamSubscription<String?> _langganan;
  late final StreamSubscription<void> _pemulihan;

  AuthStatus _status = AuthStatus.memuat;
  Profile? _profile;
  String? _idSedangDimuat; // mencegah profil yang sama dimuat dua kali
  bool _sedangProses = false;
  bool _gantiSandi = false;
  String? _galatTautan;

  AuthStatus get status => _status;
  Profile? get profile => _profile;

  /// True selama masuk/daftar berjalan (tombol menampilkan spinner).
  bool get sedangProses => _sedangProses;

  /// True setelah tautan "Lupa kata sandi" dibuka: AuthGate menampilkan layar
  /// Kata Sandi Baru sampai sandinya diganti.
  bool get gantiSandi => _gantiSandi;

  /// Tautan dari email tidak bisa dipakai (kedaluwarsa atau sudah dibuka).
  /// Ditampilkan sekali di layar Masuk.
  String? get galatTautan => _galatTautan;

  /// Aliran sesi juga menyampaikan gangguan jaringan saat sesi diperbarui;
  /// itu diurus Supabase sendiri. Yang perlu diketahui pengguna hanya tautan.
  void _saatTautanGagal(Object error) {
    if (!tautanEmailGagal(error)) return;
    _galatTautan = pesanError(error);
    notifyListeners();
  }

  void _saatSesiBerubah(String? userId) {
    if (userId == null) {
      _profile = null;
      _gantiSandi = false;
      _status = AuthStatus.belumMasuk;
      notifyListeners();
    } else if (_profile?.id != userId && _idSedangDimuat != userId) {
      _muatProfil(userId);
    }
  }

  Future<void> _muatProfil(String userId) async {
    _idSedangDimuat = userId;
    _status = AuthStatus.memuat;
    notifyListeners();
    try {
      _profile = await _profil.ambil(userId);
      _status = AuthStatus.masuk;
    } catch (_) {
      _status = AuthStatus.gagalMemuatProfil;
    } finally {
      _idSedangDimuat = null;
    }
    notifyListeners();
  }

  /// Dipanggil tombol "Coba Lagi" bila profil gagal dimuat.
  Future<void> muatUlangProfil() async {
    final userId = _auth.userIdSaatIni;
    if (userId != null) await _muatProfil(userId);
  }

  /// Mengambil profil terbaru tanpa layar memuat (mis. status verifikasi
  /// berubah). Melempar error bila gagal; profil lama tetap dipakai.
  Future<void> segarkanProfil() async {
    final userId = _profile?.id;
    if (userId != null) perbaruiProfil(await _profil.ambil(userId));
  }

  /// Memasang profil yang baru disimpan tanpa memuat ulang layar.
  void perbaruiProfil(Profile baru) {
    if (_profile?.id != baru.id) return;
    _profile = baru;
    notifyListeners();
  }

  /// Masuk dengan email & kata sandi. Mengembalikan pesan error, atau null bila berhasil.
  /// Setelah berhasil, perubahan sesi otomatis memuat profil dan AuthGate pindah layar.
  Future<String?> masuk(String email, String kataSandi) {
    _galatTautan = null;
    return _jalankan(() => _auth.masuk(email: email, kataSandi: kataSandi));
  }

  /// Tombol "Demo Pelanggan" / "Demo Mitra" / "Demo Derek".
  Future<String?> masukDemo(AkunDemo akun) {
    if (Env.demoPassword.isEmpty) {
      return Future.value('Kata sandi demo belum diatur (DEMO_PASSWORD di env.json).');
    }
    return masuk(akun.email, Env.demoPassword);
  }

  /// Membuat akun baru. Mengembalikan pesan error, atau null bila berhasil.
  /// Bila Supabase masih mewajibkan konfirmasi email, pesan menjelaskannya.
  Future<String?> daftar({
    required String email,
    required String kataSandi,
    required String namaLengkap,
    required String noHp,
    required UserRole peran,
    PartnerType? tipeMitra,
  }) async {
    var langsungMasuk = true;
    final error = await _jalankan(() async {
      langsungMasuk = await _auth.daftar(
        email: email,
        kataSandi: kataSandi,
        namaLengkap: namaLengkap,
        noHp: noHp,
        peran: peran,
        tipeMitra: tipeMitra,
      );
    });
    if (error != null) return error;
    if (!langsungMasuk) return kPesanKonfirmasiEmail;
    return null;
  }

  Future<void> keluar() => _auth.keluar();

  /// "Lupa kata sandi?": mengirim tautan ke email. Null = terkirim.
  Future<String?> kirimTautanSandi(String email) {
    _galatTautan = null;
    return _jalankan(() => _auth.kirimTautanSandi(email));
  }

  /// Menyimpan kata sandi baru, lalu lanjut ke Beranda. Null = berhasil.
  Future<String?> simpanSandiBaru(String sandi) async {
    final error = await _jalankan(() => _auth.gantiSandi(sandi));
    if (error == null) {
      _gantiSandi = false;
      notifyListeners();
    }
    return error;
  }

  /// Menghapus akun ini untuk selamanya. Null = berhasil (sudah keluar).
  Future<String?> hapusAkun() => _jalankan(_auth.hapusAkun);

  Future<String?> _jalankan(Future<void> Function() aksi) async {
    _sedangProses = true;
    notifyListeners();
    try {
      await aksi();
      return null;
    } catch (e) {
      return pesanError(e);
    } finally {
      _sedangProses = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _langganan.cancel();
    _pemulihan.cancel();
    super.dispose();
  }
}
