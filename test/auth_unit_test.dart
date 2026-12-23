import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/pesan_error.dart';
import 'package:montirgo/core/validasi.dart';
import 'package:montirgo/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('Profile.fromMap', () {
    test('membaca baris profiles dari Supabase (snake_case)', () {
      final p = Profile.fromMap({
        'id': 'abc',
        'full_name': 'Dedi Kurniawan',
        'phone': '081200000005',
        'role': 'partner',
        'partner_type': 'towing',
        'verification_status': 'pending_verification',
        'rating_avg': 4.5,
        'rating_count': 2,
        'is_online': false,
      });
      expect(p.role, UserRole.partner);
      expect(p.partnerType, PartnerType.towing);
      expect(p.partnerType!.label, 'Derek');
      expect(p.verificationStatus, VerificationStatus.pendingVerification);
      expect(p.isVerifiedPartner, isFalse);
      expect(p.firstName, 'Dedi');
    });

    test('pelanggan tanpa status verifikasi & rating 0 (numeric dari Postgres)', () {
      final p = Profile.fromMap({'id': 'x', 'full_name': 'Rina', 'role': 'customer', 'rating_avg': 0});
      expect(p.verificationStatus, isNull);
      expect(p.ratingAvg, 0);
    });

    test('needs_revision terbaca', () {
      final p = Profile.fromMap({
        'id': 'x',
        'role': 'partner',
        'partner_type': 'montir',
        'verification_status': 'needs_revision',
      });
      expect(p.verificationStatus, VerificationStatus.needsRevision);
    });
  });

  group('pesanError', () {
    test('login salah', () {
      expect(pesanError(const AuthException('Invalid login credentials')), 'Email atau kata sandi salah.');
    });
    test('email sudah terdaftar', () {
      expect(pesanError(const AuthException('User already registered')),
          'Email ini sudah terdaftar. Silakan masuk.');
    });
    test('tanpa internet', () {
      expect(pesanError(const SocketException('Failed host lookup')), contains('Tidak ada koneksi'));
    });
    test('pesan RPC database diteruskan apa adanya', () {
      expect(pesanError(const PostgrestException(message: 'Order sudah diambil mitra lain.', code: 'P0001')),
          'Order sudah diambil mitra lain.');
    });
  });

  group('validasi', () {
    test('email', () {
      expect(validasiEmail(''), isNotNull);
      expect(validasiEmail('rina@'), isNotNull);
      expect(validasiEmail(' rina@montirgo.test '), isNull);
    });
    test('kata sandi baru minimal 8', () {
      expect(validasiSandiBaru('1234567'), 'Kata sandi minimal 8 karakter.');
      expect(validasiSandiBaru('12345678'), isNull);
    });
    test('nomor HP Indonesia', () {
      expect(validasiNoHp('081234567890'), isNull);
      expect(validasiNoHp('+6281234567890'), isNull);
      expect(validasiNoHp('0812-3456-7890'), isNull);
      expect(validasiNoHp('12345'), isNotNull);
      expect(validasiNoHp('0712345678'), isNotNull);
    });
  });
}
