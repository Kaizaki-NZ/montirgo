import 'package:flutter/material.dart';

import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';

/// Kebijakan Privasi. Isinya harus selalu sama dengan yang benar-benar
/// dilakukan aplikasi; naikkan [kVersiKebijakan] bila berubah.
class KebijakanPrivasiScreen extends StatelessWidget {
  const KebijakanPrivasiScreen({super.key});

  static const _bagian = [
    (
      'Data yang kami kumpulkan',
      'Nama, nomor HP, dan email saat mendaftar. Lokasi jemput dan tujuan, '
          'kendaraan, keluhan, foto, dan isi chat saat kamu memesan. Alamat '
          'tersimpan dan kontak darurat bila kamu mengisinya.\n\n'
          'Untuk mitra: posisi selama siap menerima order, 4 digit terakhir '
          'NIK, dokumen pendaftaran, dan hasil kuis.',
    ),
    (
      'Untuk apa',
      'Mencarikan mitra terdekat, menghitung biaya, melacak perjalanan, '
          'memverifikasi mitra, dan menyimpan riwayat serta invoice. Data tidak '
          'dijual dan tidak dipakai untuk iklan.',
    ),
    (
      'Siapa yang bisa melihat',
      'Sebelum pesanan diterima, mitra di sekitar hanya melihat lokasi, jenis '
          'layanan, dan keluhanmu, tanpa nama dan nomor HP. Setelah diterima, '
          'pelanggan dan mitra saling melihat nama dan nomor HP sampai 7 hari '
          'setelah pesanan berakhir.\n\n'
          'Posisi mitra hanya terlihat oleh pelanggan yang sedang ia tangani, '
          'dan dihapus saat pesanan selesai. Dokumen mitra hanya bisa dibuka '
          'pemiliknya dan admin. Admin dapat melihat data pesanan untuk '
          'menangani masalah, tetapi tidak alamat tersimpan dan kontak daruratmu.',
    ),
    (
      'Layanan pihak lain',
      'Data disimpan di Supabase. Peta dimuat dari OpenStreetMap, dan nama '
          'alamat dicari lewat layanan lokasi di HP kamu; keduanya menerima '
          'titik peta yang sedang dibuka, tanpa nama atau akunmu.',
    ),
    (
      'Berapa lama disimpan',
      'Selama akunmu aktif. Foto KTP dan selfie mitra dihapus setelah '
          'pengajuan diputuskan. Saat akun dihapus, data pribadimu dihapus dan '
          'catatan transaksi disimpan tanpa identitas.',
    ),
    (
      'Hakmu',
      'Kamu bisa melihat dan mengubah kendaraan, alamat, dan kontak daruratmu '
          'di aplikasi, mencabut izin lokasi, kamera, dan notifikasi di '
          'Pengaturan HP, dan menghapus akun lewat Akun, Pengaturan, Hapus Akun.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kebijakan Privasi')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.pageMargin,
          AppSpace.pageMargin,
          AppSpace.pageMargin + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            'Versi $kVersiKebijakan, Desember 2026',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          for (final (judul, isi) in _bagian) ...[
            const SizedBox(height: AppSpace.lg),
            Semantics(
              header: true,
              child: Text(judul, style: text.titleMedium),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(isi, style: text.bodyMedium),
          ],
        ],
      ),
    );
  }
}
