import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Mengubah error teknis menjadi kalimat yang bisa langsung ditampilkan:
/// penyebab + cara memperbaiki (MASTER.md bagian 7).
String pesanError(Object error) {
  if (error is SocketException || error is TimeoutException || error is AuthRetryableFetchException) {
    return 'Tidak ada koneksi internet. Periksa jaringan lalu coba lagi.';
  }

  if (error is AuthException) {
    final pesan = error.message.toLowerCase();
    if (pesan.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (pesan.contains('already registered') || pesan.contains('already been registered')) {
      return 'Email ini sudah terdaftar. Silakan masuk.';
    }
    if (pesan.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Buka tautan konfirmasi di email kamu dulu.';
    }
    if (tautanEmailGagal(error)) {
      return 'Tautan dari email sudah kedaluwarsa atau pernah dipakai. Minta tautan baru.';
    }
    if (pesan.contains('different from the old')) {
      return 'Kata sandi baru harus berbeda dari yang lama.';
    }
    if (pesan.contains('password')) {
      return 'Kata sandi minimal 8 karakter.';
    }
    if (pesan.contains('rate limit') || error.statusCode == '429') {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    return 'Gagal masuk: ${error.message}';
  }

  // Pesan dari fungsi database (RPC) sudah berbahasa Indonesia.
  // Hanya pesan yang ditulis sendiri di database (Bahasa Indonesia) yang
  // ditampilkan; pesan teknis PostgreSQL tidak membantu pengguna.
  if (ditolakServer(error)) {
    return (error as PostgrestException).message;
  }

  return 'Terjadi kesalahan. Coba lagi sebentar lagi.';
}

/// Tautan dari email (ganti sandi atau konfirmasi) tidak bisa dipakai lagi, atau
/// dibuka di HP lain dari yang memintanya.
bool tautanEmailGagal(Object error) =>
    error is AuthPKCEGrantCodeExchangeError ||
    error is AuthException &&
        (error.statusCode == 'otp_expired' ||
            error.message.toLowerCase().contains('link is invalid') ||
            error.message.toLowerCase().contains('code verifier'));

/// Server menjawab dengan penolakan yang jelas (aturan di database), bukan
/// jaringan putus atau gangguan teknis.
bool ditolakServer(Object error) =>
    error is PostgrestException &&
    const {'22023', '42501', 'P0001', 'P0002'}.contains(error.code) &&
    !error.message.contains('row-level security') &&
    !error.message.contains('permission denied');
