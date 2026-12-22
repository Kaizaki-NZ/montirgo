import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/pengajuan_mitra.dart';
import '../../../models/profile.dart';
import '../../../providers/pendaftaran_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/foto_pendaftaran.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/status_chip.dart';
import 'alur_pendaftaran.dart';
import 'bukti_keahlian_screen.dart';

/// Layar 34 Status Pengajuan dan 35 Perlu Revisi. Isinya berganti sendiri
/// saat admin memutuskan.
class StatusPengajuanScreen extends StatefulWidget {
  const StatusPengajuanScreen({super.key});

  @override
  State<StatusPengajuanScreen> createState() => _StatusPengajuanScreenState();
}

class _StatusPengajuanScreenState extends State<StatusPengajuanScreen> {
  bool _proses = false;
  String? _galat;

  Future<void> _jalankan(
    Future<String?> Function() aksi, {
    VoidCallback? berhasil,
  }) async {
    setState(() {
      _proses = true;
      _galat = null;
    });
    final galat = await aksi();
    if (!mounted) return;
    setState(() {
      _proses = false;
      _galat = galat;
    });
    if (galat == null) berhasil?.call();
  }

  @override
  Widget build(BuildContext context) {
    final daftar = context.watch<PendaftaranProvider>();
    final pengajuan = daftar.pengajuan;
    final revisi = daftar.status == VerificationStatus.needsRevision;
    final tombol = _tombol(daftar);

    return Scaffold(
      appBar: AppBar(title: Text(revisi ? 'Perlu Revisi' : 'Status Pengajuan')),
      body: RefreshIndicator(
        onRefresh: daftar.muat,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            ..._kepala(context, daftar.status),
            if (pengajuan != null)
              if (revisi)
                ..._isiRevisi(context, daftar, pengajuan)
              else
                ..._isiStatus(context, daftar.status, pengajuan),
            if (daftar.galat != null) ...[
              const SizedBox(height: AppSpace.md),
              ErrorBanner(pesan: daftar.galat!),
            ],
          ],
        ),
      ),
      bottomNavigationBar: tombol == null
          ? null
          : BarBawah(galat: _galat, child: tombol),
    );
  }

  Widget? _tombol(PendaftaranProvider daftar) {
    final pengajuan = daftar.pengajuan;
    switch (daftar.status) {
      case VerificationStatus.verified:
        return PrimaryButton(
          label: 'Buka Beranda Mitra',
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
        );
      case VerificationStatus.needsRevision:
        final beres =
            pengajuan != null && !pengajuan.dokumen.any((d) => d.perluUlang);
        return PrimaryButton(
          label: 'Kirim Ulang Pengajuan',
          loadingLabel: 'Mengirim…',
          isLoading: _proses,
          onPressed: beres && !daftar.adaUnggahan
              ? () => _jalankan(daftar.kirimPengajuan)
              : null,
        );
      case VerificationStatus.rejected:
        if (pengajuan == null || pengajuan.daftarUlangMulai != null) {
          return null;
        }
        return PrimaryButton(
          label: 'Daftar Ulang',
          isLoading: _proses,
          onPressed: () => _jalankan(
            daftar.daftarUlang,
            berhasil: () => gantiLangkah(context, layarPendaftaran(daftar)),
          ),
        );
      case VerificationStatus.draft:
        // Mis. akun demo diulang dari HP lain saat layar ini terbuka.
        return PrimaryButton(
          label: 'Lanjutkan Pendaftaran',
          onPressed: () => gantiLangkah(context, layarPendaftaran(daftar)),
        );
      case VerificationStatus.pendingVerification:
      case VerificationStatus.suspended:
        return null;
    }
  }

  List<Widget> _kepala(BuildContext context, VerificationStatus status) {
    final (
      String chip,
      ChipTone nada,
      IconData ikon,
      String judul,
    ) = switch (status) {
      VerificationStatus.verified => (
        'Terverifikasi',
        ChipTone.success,
        AppIcons.sealCheck,
        'Akunmu sudah terverifikasi',
      ),
      VerificationStatus.needsRevision => (
        'Perlu Perbaikan',
        ChipTone.brand,
        AppIcons.warningCircle,
        'Perbaiki bagian yang diminta',
      ),
      VerificationStatus.rejected => (
        'Ditolak',
        ChipTone.danger,
        AppIcons.xCircle,
        'Pengajuan belum disetujui',
      ),
      VerificationStatus.suspended => (
        'Nonaktif',
        ChipTone.danger,
        AppIcons.lock,
        'Akun dinonaktifkan sementara',
      ),
      VerificationStatus.draft => (
        'Belum Dikirim',
        ChipTone.navy,
        AppIcons.notePencil,
        'Pendaftaran belum selesai',
      ),
      VerificationStatus.pendingVerification => (
        'Menunggu Verifikasi',
        ChipTone.brand,
        AppIcons.clock,
        'Pengajuan sedang ditinjau',
      ),
    };
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: StatusChip(label: chip, tone: nada, icon: ikon),
      ),
      const SizedBox(height: AppSpace.xs),
      Text(judul, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: AppSpace.md),
    ];
  }

  List<Widget> _isiStatus(
    BuildContext context,
    VerificationStatus status,
    PengajuanMitra pengajuan,
  ) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final ditolak = status == VerificationStatus.rejected;
    final verified = status == VerificationStatus.verified;
    final kuis = pengajuan.kuisTerbaik;
    final dikirim = pengajuan.dikirim;
    final ulang = pengajuan.daftarUlangMulai;
    final catatan = pengajuan.catatanAdmin;
    return [
      if (ditolak) ...[
        _Catatan(catatan ?? 'Hubungi admin untuk alasannya.', bahaya: true),
        const SizedBox(height: AppSpace.sm),
      ],
      AppCard(
        child: Column(
          children: [
            const _Tahap('Akun dibuat', 'Selesai', _Keadaan.selesai),
            const _Tahap('Dokumen diunggah', 'Selesai', _Keadaan.selesai),
            const _Tahap('Bukti keahlian', 'Selesai', _Keadaan.selesai),
            _Tahap(
              kuis?.skor == null
                  ? 'Kuis'
                  : 'Kuis lulus ${kuis!.skor}/${kuis.total}',
              'Selesai',
              _Keadaan.selesai,
            ),
            _Tahap(
              'Pemeriksaan admin',
              ditolak
                  ? 'Ditolak'
                  : verified
                  ? 'Disetujui'
                  : 'Sedang diproses, maksimal 3 hari kerja',
              ditolak
                  ? _Keadaan.gagal
                  : verified
                  ? _Keadaan.selesai
                  : _Keadaan.berjalan,
            ),
            _Tahap(
              'Aktif menerima order',
              verified ? 'Nyalakan Siap Terima Order di Beranda' : 'Belum',
              verified ? _Keadaan.selesai : _Keadaan.menunggu,
              terakhir: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.sm),
      Text(
        verified
            ? 'Kamu mulai dengan masa percobaan: maksimal 3 order per hari'
                  '${context.read<PendaftaranProvider>().tipe == PartnerType.towing ? '' : ' dan hanya layanan ringan'}'
                  ', sampai 10 order selesai dengan rating minimal 4,0.'
            : ditolak
            ? ulang == null
                  ? 'Kamu bisa mendaftar ulang sekarang. Hasil kuismu tetap '
                        'berlaku.'
                  : 'Kamu bisa mendaftar ulang mulai ${formatTanggal(ulang)}. '
                        'Foto dokumenmu dihapus.'
            : status == VerificationStatus.pendingVerification
            ? '${dikirim == null ? '' : 'Dikirim ${formatTanggalJam(dikirim)}. '}'
                  'Hasilnya muncul di layar ini. Tarik ke bawah untuk '
                  'memeriksa.'
            : '',
        style: text.bodySmall?.copyWith(color: p.textSecondary),
      ),
    ];
  }

  List<Widget> _isiRevisi(
    BuildContext context,
    PendaftaranProvider daftar,
    PengajuanMitra pengajuan,
  ) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final semua = [
      ...dokumenWajib(daftar.tipe),
      ...buktiWajib(daftar.tipe),
      for (final s in dokumenOpsional)
        if (pengajuan.foto(s) != null) s,
    ];
    // Foto yang diminta tetap di atas setelah diunggah ulang (belum
    // diperiksa lagi), supaya urutannya tidak melompat.
    final diminta = semua
        .where((s) => pengajuan.foto(s)?.diterima != true)
        .toList();
    final diterima = semua.where((s) => !diminta.contains(s)).toList();
    return [
      _Catatan(pengajuan.catatanAdmin ?? 'Periksa lagi isianmu.'),
      if (diminta.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        Text('Unggah ulang', style: text.titleSmall),
        const SizedBox(height: AppSpace.xs),
        for (final s in diminta) ...[
          KartuDokumen(slot: s),
          const SizedBox(height: AppSpace.xs),
        ],
      ],
      const SizedBox(height: AppSpace.sm),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const BuktiKeahlianScreen(revisi: true),
          ),
        ),
        icon: const Icon(AppIcons.notePencil),
        label: const Text('Ubah Data Keahlian'),
      ),
      if (diterima.isNotEmpty) ...[
        const SizedBox(height: AppSpace.lg),
        Text('Sudah diterima', style: text.titleSmall),
        const SizedBox(height: AppSpace.xs),
        for (final s in diterima)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Row(
              children: [
                Icon(AppIconsFill.checkCircle, size: 20, color: p.success),
                const SizedBox(width: AppSpace.xs),
                Expanded(child: Text(labelSlot(s), style: text.bodyMedium)),
              ],
            ),
          ),
      ],
    ];
  }
}

class _Catatan extends StatelessWidget {
  const _Catatan(this.isi, {this.bahaya = false});

  final String isi;
  final bool bahaya;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: bahaya ? p.dangerTint : p.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: bahaya ? null : Border.all(color: p.brandBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catatan admin',
            style: text.labelMedium?.copyWith(
              color: bahaya ? p.danger : p.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(isi, style: text.bodyMedium),
        ],
      ),
    );
  }
}

enum _Keadaan { selesai, berjalan, menunggu, gagal }

class _Tahap extends StatelessWidget {
  const _Tahap(
    this.judul,
    this.keterangan,
    this.keadaan, {
    this.terakhir = false,
  });

  final String judul;
  final String keterangan;
  final _Keadaan keadaan;
  final bool terakhir;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final (IconData ikon, Color warna, Color latar) = switch (keadaan) {
      _Keadaan.selesai => (AppIcons.check, p.success, p.successTint),
      _Keadaan.berjalan => (AppIcons.hourglassMedium, p.brand, p.brandTint),
      _Keadaan.menunggu => (AppIcons.circle, p.textSecondary, p.surfaceSubtle),
      _Keadaan.gagal => (AppIcons.x, p.danger, p.dangerTint),
    };
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsets.only(bottom: terakhir ? 0 : AppSpace.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: latar,
              child: Icon(ikon, size: 16, color: warna),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    judul,
                    style: text.titleSmall?.copyWith(
                      color: switch (keadaan) {
                        _Keadaan.berjalan => p.primary,
                        _Keadaan.menunggu => p.textSecondary,
                        _ => null,
                      },
                    ),
                  ),
                  Text(keterangan, style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
