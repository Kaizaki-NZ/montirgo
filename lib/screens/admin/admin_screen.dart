import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/pengajuan_mitra.dart';
import '../../models/profile.dart';
import '../../providers/verifikasi_provider.dart';
import '../../services/pendaftaran_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chip_pilihan.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/konfirmasi_keluar.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';
import 'detail_verifikasi_screen.dart';

/// Layar 37 Verifikasi Mitra: daftar pengajuan per status.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          VerifikasiProvider(context.read<PendaftaranService>())..muat(),
      child: const _Daftar(),
    );
  }
}

const _filter = {
  VerificationStatus.pendingVerification: 'Menunggu',
  VerificationStatus.needsRevision: 'Perlu Revisi',
  VerificationStatus.verified: 'Disetujui',
  VerificationStatus.rejected: 'Ditolak',
};

class _Daftar extends StatefulWidget {
  const _Daftar();

  @override
  State<_Daftar> createState() => _DaftarState();
}

class _DaftarState extends State<_Daftar> {
  var _pilihan = VerificationStatus.pendingVerification;
  late final AppLifecycleListener _siklus;

  @override
  void initState() {
    super.initState();
    // Pengajuan baru bisa masuk selagi aplikasi di latar.
    _siklus = AppLifecycleListener(
      onResume: () => context.read<VerifikasiProvider>().muat(),
    );
  }

  @override
  void dispose() {
    _siklus.dispose();
    super.dispose();
  }

  void _buka(PengajuanMitra pengajuan) {
    final verifikasi = context.read<VerifikasiProvider>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: verifikasi,
          child: DetailVerifikasiScreen(pengajuan: pengajuan),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verifikasi = context.watch<VerifikasiProvider>();
    final daftar = verifikasi.daftar(_pilihan);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifikasi Mitra'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(AppIcons.signOut),
            onPressed: () => konfirmasiKeluar(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: verifikasi.muat,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in _filter.entries) ...[
                    ChipPilihan(
                      label: verifikasi.adaData
                          ? '${f.value} (${verifikasi.daftar(f.key).length})'
                          : f.value,
                      dipilih: _pilihan == f.key,
                      onTap: () => setState(() => _pilihan = f.key),
                    ),
                    const SizedBox(width: AppSpace.xs),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (verifikasi.galat != null) ...[
              ErrorBanner(pesan: verifikasi.galat!),
              const SizedBox(height: AppSpace.sm),
              OutlinedButton(
                onPressed: verifikasi.muat,
                child: const Text('Coba Lagi'),
              ),
              const SizedBox(height: AppSpace.sm),
            ],
            if (verifikasi.memuatAwal)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (verifikasi.adaData && daftar.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: SegeraHadir(
                  icon: AppIcons.sealCheck,
                  judul: 'Tidak ada pengajuan',
                  isi: _pilihan == VerificationStatus.pendingVerification
                      ? 'Semua pengajuan mitra sudah ditinjau.'
                      : 'Belum ada pengajuan berstatus '
                            '${_filter[_pilihan]!.toLowerCase()}.',
                ),
              )
            else
              for (final p in daftar) ...[
                _Kartu(pengajuan: p, onTap: () => _buka(p)),
                const SizedBox(height: AppSpace.sm),
              ],
          ],
        ),
      ),
    );
  }
}

class _Kartu extends StatelessWidget {
  const _Kartu({required this.pengajuan, required this.onTap});

  final PengajuanMitra pengajuan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final profil = pengajuan.profil!;
    final kuis = pengajuan.kuisTerbaik;
    final menunggu =
        profil.verificationStatus == VerificationStatus.pendingVerification;
    final waktu = menunggu ? pengajuan.dikirim : pengajuan.ditinjau;
    return MergeSemantics(
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: p.navyTint,
              child: MediaQuery.withNoTextScaling(
                child: Text(
                  inisial(profil.fullName),
                  style: text.titleSmall?.copyWith(color: p.navy),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profil.fullName, style: text.titleMedium),
                  const SizedBox(height: AppSpace.xxs),
                  Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xxs,
                    children: [
                      StatusChip(
                        label: profil.partnerType?.label ?? 'Mitra',
                        tone: ChipTone.navy,
                      ),
                      if (kuis?.skor != null)
                        StatusChip(
                          label: 'Kuis ${kuis!.skor}/${kuis.total}',
                          tone: kuis.lulus ? ChipTone.success : ChipTone.danger,
                        ),
                    ],
                  ),
                  if (waktu != null) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      '${menunggu ? 'Masuk' : 'Diputuskan'} '
                      '${formatLalu(waktu)}',
                      style: text.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            Icon(AppIcons.caretRight, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}
