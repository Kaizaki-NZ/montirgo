/// Validasi isian form. Mengembalikan pesan error (penyebab + cara memperbaiki),
/// atau null bila isian benar. Dipakai sebagai `validator:` di TextFormField.
library;

final _polaEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validasiEmail(String? nilai) {
  final email = (nilai ?? '').trim();
  if (email.isEmpty) return 'Isi email kamu.';
  if (!_polaEmail.hasMatch(email)) return 'Format email belum benar, contoh: nama@email.com';
  return null;
}

/// Saat Masuk cukup tidak kosong; aturan panjang dicek saat Daftar.
String? validasiSandiMasuk(String? nilai) {
  if ((nilai ?? '').isEmpty) return 'Isi kata sandi kamu.';
  return null;
}

String? validasiSandiBaru(String? nilai) {
  if ((nilai ?? '').length < 8) return 'Kata sandi minimal 8 karakter.';
  return null;
}

String? validasiNama(String? nilai) {
  if ((nilai ?? '').trim().length < 2) return 'Isi nama lengkap kamu.';
  return null;
}

/// Nomor HP Indonesia: diawali 08 atau +628, total 10–15 digit.
String? validasiNoHp(String? nilai) {
  final angka = (nilai ?? '').replaceAll(RegExp(r'[\s-]'), '');
  if (angka.isEmpty) return 'Isi nomor HP kamu.';
  if (!RegExp(r'^(08|\+628)\d{8,12}$').hasMatch(angka)) {
    return 'Nomor HP diawali 08 atau +628, contoh: 081234567890';
  }
  return null;
}
