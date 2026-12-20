import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/konfirmasi_keluar.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/segera_hadir.dart';

/// Layar 36 Beranda Mitra Terkunci: mitra yang belum terverifikasi belum bisa
/// menerima order. Layar ini menjelaskan alasannya dan langkah berikutnya.
class BerandaMitraTerkunciScreen extends StatelessWidget {
  const BerandaMitraTerkunciScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final profil = context.watch<AuthProvider>().profile;
    final status = profil?.verificationStatus ?? VerificationStatus.draft;

    final (IconData ikon, IconTileTone nada, String judul, String isi, String? tombol) = switch (status) {
      VerificationStatus.pendingVerification => (
          AppIcons.hourglassMedium,
          IconTileTone.brand,
          'Pengajuan sedang ditinjau',
          'Admin sedang memeriksa dokumen dan hasil kuismu. Kamu belum bisa menerima order sampai akun terverifikasi.',
          null,
        ),
      VerificationStatus.needsRevision => (
          AppIcons.warningCircle,
          IconTileTone.brand,
          'Pengajuan perlu diperbaiki',
          'Admin meminta beberapa perbaikan. Perbaiki bagian yang ditandai, lalu kirim ulang.',
          'Lihat yang Perlu Diperbaiki',
        ),
      VerificationStatus.rejected => (
          AppIcons.xCircle,
          IconTileTone.danger,
          'Pengajuan ditolak',
          'Maaf, pengajuanmu belum bisa disetujui. Alasan penolakan tercantum di Status Pengajuan.',
          null,
        ),
      VerificationStatus.suspended => (
          AppIcons.lock,
          IconTileTone.danger,
          'Akun dinonaktifkan sementara',
          'Hubungi admin MontirGo untuk informasi lebih lanjut.',
          null,
        ),
      _ => (
          AppIcons.identificationCard,
          IconTileTone.brand,
          'Lengkapi pendaftaranmu',
          'Akunmu sudah dibuat. Unggah dokumen, bukti keahlian, lalu ikuti kuis singkat supaya bisa menerima order.',
          'Lanjutkan Pendaftaran',
        ),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('MontirGo Mitra'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(AppIcons.signOut),
            onPressed: () => konfirmasiKeluar(context),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.lg,
          AppSpace.pageMargin,
          AppSpace.pageMargin + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Center(child: IconTile(icon: ikon, tone: nada)),
          const SizedBox(height: AppSpace.lg),
          Text(judul, style: text.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.xs),
          Text(
            isi,
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.lg),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Yang terjadi berikutnya', style: text.titleSmall),
                const SizedBox(height: AppSpace.sm),
                const _Langkah(nomor: 1, teks: 'Lengkapi dokumen, bukti keahlian, dan kuis.'),
                const _Langkah(nomor: 2, teks: 'Admin memeriksa pengajuanmu.'),
                const _Langkah(
                  nomor: 3,
                  teks: 'Setelah terverifikasi, nyalakan "Siap Terima Order" di Beranda.',
                ),
              ],
            ),
          ),
          if (tombol != null) ...[
            const SizedBox(height: AppSpace.lg),
            PrimaryButton(
              label: tombol,
              onPressed: () => tampilkanSegeraHadir(context, 'Pendaftaran mitra'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Langkah extends StatelessWidget {
  const _Langkah({required this.nomor, required this.teks});

  final int nomor;
  final String teks;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: p.navyTint,
            child: Text('$nomor', style: text.labelSmall?.copyWith(color: p.navy)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(teks, style: text.bodyMedium)),
        ],
      ),
    );
  }
}
