import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../models/profile.dart';
import '../../../providers/pendaftaran_provider.dart';
import '../../../widgets/status_chip.dart';
import 'bukti_keahlian_screen.dart';
import 'dokumen_screen.dart';
import 'kuis_screen.dart';
import 'status_pengajuan_screen.dart';

/// Layar langkah pertama yang belum selesai (ALUR.md bagian 3).
Widget layarPendaftaran(PendaftaranProvider daftar) {
  final p = daftar.pengajuan;
  final tipe = daftar.tipe;
  if (daftar.status != VerificationStatus.draft) {
    return const StatusPengajuanScreen();
  }
  if (p == null || !p.dokumenLengkap(tipe)) return const DokumenScreen();
  if (!p.keahlianLengkap(tipe)) return const BuktiKeahlianScreen();
  return const KuisScreen();
}

/// Membuka pendaftaran di langkah yang belum selesai.
void lanjutkanPendaftaran(BuildContext context) {
  final layar = layarPendaftaran(context.read<PendaftaranProvider>());
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => layar));
}

/// Berpindah ke langkah berikutnya; Kembali tetap menuju Beranda.
void gantiLangkah(BuildContext context, Widget layar) {
  Navigator.of(context)
      .pushReplacement(MaterialPageRoute<void>(builder: (_) => layar));
}

/// AppBar layar pendaftaran dengan chip "Langkah n dari 4".
AppBar appBarLangkah(String judul, int langkah) => AppBar(
  title: Text(judul),
  actions: [
    // Mengecil di layar sempit dengan teks besar, supaya judul tetap muat.
    Builder(
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.4,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: StatusChip(label: 'Langkah $langkah dari 4'),
        ),
      ),
    ),
    const SizedBox(width: AppSpace.pageMargin),
  ],
);
