import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Berbagi keluar aplikasi: menu Bagikan bawaan HP, WhatsApp, dan telepon.
/// Aplikasi hanya menyiapkan isinya; pengguna sendiri yang menekan kirim.
class BagikanService {
  Future<void> teks(String isi) =>
      SharePlus.instance.share(ShareParams(text: isi));

  /// Membagikan satu gambar PNG, mis. invoice.
  Future<void> gambar(
    Uint8List png, {
    required String namaFile,
    required String teks,
  }) => SharePlus.instance.share(
    ShareParams(
      text: teks,
      files: [XFile.fromData(png, mimeType: 'image/png')],
      fileNameOverrides: [namaFile],
    ),
  );

  /// Membuka chat WhatsApp ke [hp] dengan [isi] sudah terketik. Mengembalikan
  /// false bila tidak ada aplikasi yang bisa membukanya.
  Future<bool> whatsapp(String hp, String isi) =>
      _buka(tautanWhatsApp(hp, isi));

  /// Membuka aplikasi telepon dengan [nomor] terisi (belum menelepon).
  Future<bool> telepon(String nomor) => _buka(Uri(scheme: 'tel', path: nomor));

  Future<bool> _buka(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

/// wa.me meminta nomor internasional tanpa tanda +: 0812… → 62812….
Uri tautanWhatsApp(String hp, String isi) {
  var angka = hp.replaceAll(RegExp(r'\D'), '');
  if (angka.startsWith('0')) angka = '62${angka.substring(1)}';
  // Bukan queryParameters: itu menulis spasi sebagai "+", yang tampil apa
  // adanya di pesan WhatsApp.
  return Uri.parse('https://wa.me/$angka?text=${Uri.encodeComponent(isi)}');
}
