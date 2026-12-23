import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/pendaftaran_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/konfirmasi_keluar.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/ulangi_pendaftaran.dart';
import '../shared/pengaturan_screen.dart';
import 'daftar/alur_pendaftaran.dart';
import 'layanan_tarif_screen.dart';

/// Layar 36 Beranda Mitra Terkunci: mitra yang belum terverifikasi belum bisa
/// menerima order. Layar ini menjelaskan alasannya dan langkah berikutnya.
class BerandaMitraTerkunciScreen extends StatelessWidget {
  const BerandaMitraTerkunciScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = context.watch<PendaftaranProvider>();
    final profil = context.watch<AuthProvider>().profile;
    if (profil == null) return const Scaffold();
    final status = profil.verificationStatus ?? VerificationStatus.draft;
    final bisaPilihLayanan =
        status != VerificationStatus.rejected &&
        status != VerificationStatus.suspended;

    final (
      IconData ikon,
      Color warna,
      String judul,
      String isi,
      String? tombol,
    ) = switch (status) {
      VerificationStatus.pendingVerification => (
        AppIcons.hourglassMedium,
        p.brand,
        'Pengajuan sedang ditinjau',
        'Admin memeriksa dokumen dan hasil kuismu, maksimal 3 hari kerja.',
        'Lihat Status',
      ),
      VerificationStatus.needsRevision => (
        AppIcons.warningCircle,
        p.brand,
        'Pengajuan perlu diperbaiki',
        'Perbaiki bagian yang diminta admin, lalu kirim ulang.',
        'Lihat yang Perlu Diperbaiki',
      ),
      VerificationStatus.rejected => (
        AppIcons.xCircle,
        p.danger,
        'Pengajuan belum disetujui',
        'Alasannya tercantum di Status Pengajuan.',
        'Lihat Status',
      ),
      VerificationStatus.suspended => (
        AppIcons.lock,
        p.danger,
        'Akun dinonaktifkan sementara',
        'Hubungi admin MontirGo untuk informasi lebih lanjut.',
        null,
      ),
      _ => (
        AppIcons.identificationCard,
        p.brand,
        'Lengkapi pendaftaranmu',
        'Unggah dokumen dan bukti keahlian, lalu ikuti kuis singkat supaya '
            'bisa menerima order.',
        'Lanjutkan Pendaftaran',
      ),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('MontirGo Mitra'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(AppIcons.gearSix),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PengaturanScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(AppIcons.signOut),
            onPressed: () => konfirmasiKeluar(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: daftar.muat,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.pageMargin,
            AppSpace.pageMargin,
            AppSpace.pageMargin + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Text('Halo, ${profil.firstName}', style: text.headlineSmall),
            const SizedBox(height: AppSpace.xxs),
            Text(
              'Mitra ${profil.partnerType?.label ?? ''}',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpace.md),
            AppCard(
              child: MergeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Siap Terima Order', style: text.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            'Bisa dinyalakan setelah akunmu terverifikasi.',
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Icon(AppIcons.lock, size: 20, color: p.textSecondary),
                    const Switch(value: false, onChanged: null),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            AppCard(
              isActive: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(ikon, color: warna),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(judul, style: text.titleMedium),
                            const SizedBox(height: 2),
                            Text(isi, style: text.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (tombol != null) ...[
                    const SizedBox(height: AppSpace.md),
                    PrimaryButton(
                      label: tombol,
                      isLoading: daftar.memuatAwal,
                      loadingLabel: 'Memuat…',
                      // Tanpa data, langkah yang belum selesai tidak diketahui.
                      onPressed: daftar.sudahMuat
                          ? () => lanjutkanPendaftaran(context)
                          : null,
                    ),
                  ],
                ],
              ),
            ),
            if (daftar.galat != null) ...[
              const SizedBox(height: AppSpace.sm),
              ErrorBanner(pesan: daftar.galat!),
              TextButton(
                onPressed: daftar.muat,
                child: const Text('Coba Lagi'),
              ),
            ],
            if (bisaPilihLayanan) ...[
              const SizedBox(height: AppSpace.sm),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status == VerificationStatus.pendingVerification
                          ? 'Sambil menunggu: pilih layanan yang kamu kerjakan'
                          : 'Pilih layanan yang kamu kerjakan',
                      style: text.titleSmall,
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      'Tarif ditetapkan MontirGo. Kamu cukup memilih layanan '
                      'dan radius kerja.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: AppSpace.sm),
                    OutlinedButton.icon(
                      onPressed: () => _aturLayanan(context, profil),
                      icon: const Icon(AppIcons.wrench),
                      label: const Text('Atur Layanan'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Yang terjadi berikutnya', style: text.titleSmall),
                    const SizedBox(height: AppSpace.sm),
                    for (final (i, langkah) in [
                      if (status == VerificationStatus.draft)
                        'Kamu melengkapi dokumen, bukti keahlian, dan kuis.',
                      if (status == VerificationStatus.needsRevision)
                        'Kamu mengirim ulang bagian yang diminta.',
                      'Admin memeriksa pengajuanmu.',
                      'Hasilnya muncul di sini, dan sebagai notifikasi selama '
                          'aplikasi terbuka.',
                      'Setelah disetujui, nyalakan Siap Terima Order.',
                    ].indexed)
                      _Langkah(nomor: i + 1, teks: langkah),
                  ],
                ),
              ),
            ],
            if (kShowDemoTools &&
                profil.isDemo &&
                daftar.pengajuan != null) ...[
              const SizedBox(height: AppSpace.sm),
              TextButton.icon(
                onPressed: () => ulangiPendaftaranDemo(context),
                icon: const Icon(AppIcons.arrowCounterClockwise),
                label: const Text('Ulangi Pendaftaran (alat demo)'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _aturLayanan(BuildContext context, Profile profil) {
    final auth = context.read<AuthProvider>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LayananTarifScreen(
          // Mitra baru mulai dengan masa percobaan (hanya layanan ringan).
          profil: profil.dalamPercobaan(),
          onTersimpan: (baru, _) => auth.perbaruiProfil(baru),
        ),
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
            child: Text(
              '$nomor',
              style: text.labelSmall?.copyWith(color: p.navy),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(teks, style: text.bodyMedium)),
        ],
      ),
    );
  }
}
