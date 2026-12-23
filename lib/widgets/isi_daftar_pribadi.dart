import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';
import '../providers/data_pribadi_provider.dart';
import 'bar_bawah.dart';
import 'error_banner.dart';
import 'primary_button.dart';
import 'segera_hadir.dart';

/// Kerangka layar daftar pribadi (Alamat Tersimpan, Kontak Darurat): memuat,
/// gagal, kosong, daftar, dan tombol Tambah di bawah.
class KerangkaDaftarPribadi<T> extends StatelessWidget {
  const KerangkaDaftarPribadi({
    super.key,
    required this.judul,
    required this.data,
    required this.kosong,
    required this.keterangan,
    required this.labelTambah,
    required this.onTambah,
    required this.baris,
  });

  final String judul;
  final DaftarPribadiProvider<T> data;
  final SegeraHadir kosong;
  final String keterangan;
  final String labelTambah;
  final VoidCallback onTambah;
  final Widget Function(T isi) baris;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = data.daftar;
    final galat = data.galat;
    return Scaffold(
      appBar: AppBar(title: Text(judul)),
      body: daftar == null && galat == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: data.muat,
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                children: [
                  if (galat != null) ...[
                    ErrorBanner(pesan: galat),
                    const SizedBox(height: AppSpace.sm),
                    OutlinedButton(
                      onPressed: data.muat,
                      child: const Text('Coba Lagi'),
                    ),
                    const SizedBox(height: AppSpace.md),
                  ],
                  if (daftar != null && daftar.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xl),
                      child: kosong,
                    )
                  else if (daftar != null) ...[
                    Material(
                      color: p.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        side: BorderSide(color: p.border),
                      ),
                      child: Column(
                        children: [
                          for (final (i, isi) in daftar.indexed) ...[
                            if (i > 0) Divider(height: 1, color: p.border),
                            baris(isi),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      data.penuh
                          ? 'Sudah ${data.maksimal}, jumlah paling banyak. '
                                'Hapus salah satu untuk menambah yang baru.'
                          : keterangan,
                      style: text.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: BarBawah(
        child: PrimaryButton(
          label: labelTambah,
          onPressed: daftar == null || data.penuh ? null : onTambah,
        ),
      ),
    );
  }
}

/// Konfirmasi sebelum menghapus satu isi daftar.
Future<bool> konfirmasiHapus(
  BuildContext context, {
  required String judul,
  required String isi,
}) async {
  final p = AppPalette.of(context);
  final ya = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(judul),
      content: Text(isi),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: p.danger),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return ya ?? false;
}
