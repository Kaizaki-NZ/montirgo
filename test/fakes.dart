import 'dart:async';

import 'package:montirgo/models/profile.dart';
import 'package:montirgo/services/auth_service.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/services/profile_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pengganti AuthService di tes: akun disimpan di memori, tanpa internet.
class FakeAuthService implements AuthService {
  FakeAuthService({this.userIdAwal});

  /// Akun yang bisa dipakai masuk: email → (kata sandi, id pengguna).
  final Map<String, (String, String)> akun = {};
  final String? userIdAwal;
  final _sesi = StreamController<String?>.broadcast();
  late String? _userId = userIdAwal;

  /// Isian terakhir yang dikirim ke daftar().
  Map<String, Object?>? daftarTerakhir;

  /// Nilai kembalian daftar(): true = langsung masuk.
  bool daftarLangsungMasuk = true;

  @override
  String? get userIdSaatIni => _userId;

  @override
  Stream<String?> get perubahanSesi => _sesi.stream;

  @override
  Future<void> masuk({required String email, required String kataSandi}) async {
    final data = akun[email.trim()];
    if (data == null || data.$1 != kataSandi) {
      throw const AuthException('Invalid login credentials', statusCode: '400');
    }
    _userId = data.$2;
    _sesi.add(_userId);
  }

  @override
  Future<bool> daftar({
    required String email,
    required String kataSandi,
    required String namaLengkap,
    required String noHp,
    required UserRole peran,
    PartnerType? tipeMitra,
  }) async {
    daftarTerakhir = {
      'email': email,
      'nama': namaLengkap,
      'noHp': noHp,
      'peran': peran,
      'tipeMitra': tipeMitra,
    };
    return daftarLangsungMasuk;
  }

  @override
  Future<void> keluar() async {
    _userId = null;
    _sesi.add(null);
  }
}

/// Pengganti ProfileService: profil disimpan di memori.
class FakeProfileService implements ProfileService {
  final Map<String, Profile> profil = {};

  @override
  Future<Profile> ambil(String userId) async {
    final hasil = profil[userId];
    if (hasil == null) throw StateError('profil tidak ada');
    return hasil;
  }

  @override
  Future<List<Profile>> mitraMenungguVerifikasi() async => profil.values
      .where((p) => p.verificationStatus == VerificationStatus.pendingVerification)
      .toList();
}

/// Pengganti LocationService: izin bisa diatur dari tes.
class FakeLocationService implements LocationService {
  FakeLocationService(this.izin);

  IzinLokasi izin;

  @override
  Future<IzinLokasi> cekIzin() async => izin;

  @override
  Future<IzinLokasi> mintaIzin() async => izin;

  @override
  Future<void> bukaPengaturanAplikasi() async {}

  @override
  Future<void> bukaPengaturanLokasi() async {}
}

const rina = Profile(id: 'u-rina', fullName: 'Rina Wulandari', role: UserRole.customer);
const budi = Profile(
  id: 'u-budi',
  fullName: 'Budi Santoso',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.verified,
  ratingAvg: 4.67,
);
const dedi = Profile(
  id: 'u-dedi',
  fullName: 'Dedi Kurniawan',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.pendingVerification,
);
const admin = Profile(id: 'u-admin', fullName: 'Admin MontirGo', role: UserRole.admin);
