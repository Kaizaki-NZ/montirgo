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
    if (pesan.contains('password')) {
      return 'Kata sandi minimal 8 karakter.';
    }
    if (pesan.contains('rate limit') || error.statusCode == '429') {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    return 'Gagal masuk: ${error.message}';
  }

  // Pesan dari fungsi database (RPC) sudah berbahasa Indonesia.
  if (error is PostgrestException) {
    return error.message;
  }

  return 'Terjadi kesalahan. Coba lagi sebentar lagi.';
}
