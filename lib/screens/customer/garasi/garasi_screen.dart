import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/vehicle.dart';
import '../../../providers/garasi_provider.dart';
import '../../../providers/pesanan_aktif_provider.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/segera_hadir.dart';
import '../../../widgets/status_chip.dart';
import 'baris_pengingat.dart';
import 'pengingat_servis_screen.dart';
import 'tambah_kendaraan_screen.dart';

/// Layar 22 Garasi (Stitch 22): kartu kendaraan yang bisa digeser ke kiri
/// untuk dihapus (Dismissible + Urungkan 4 detik), ketuk untuk mengubah.
class GarasiScreen extends StatelessWidget {
  const GarasiScreen({super.key});

  Future<void> _bukaForm(BuildContext context, {Vehicle? awal}) async {
    final garasi = context.read<GarasiProvider>();
    final hasil = await Navigator.of(context).push<Vehicle>(
      MaterialPageRoute(builder: (_) => TambahKendaraanScreen(awal: awal)),
    );
    if (hasil != null) await garasi.muat();
  }

  Future<void> _bukaPengingat(BuildContext context, Vehicle v) async {
    final pesanan = context.read<PesananAktifProvider>();
    await PengingatServisScreen.buka(context, v);
    pesanan.muat(); // servis mungkin baru dijadwalkan dari sana
  }

  Future<bool> _konfirmasiHapus(BuildContext context, Vehicle v) async {
    final p = AppPalette.of(context);
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus ${v.nama}?'),
        content: Text(
          'Kendaraan ${v.plateNumber} dihapus dari Garasi. Riwayat pesanan '
          'lama tetap tersimpan.',
        ),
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

  void _hapus(BuildContext context, Vehicle v) {
    final garasi = context.read<GarasiProvider>();
    garasi.hapus(v);
    final pesan = ScaffoldMessenger.of(context);
    pesan.hideCurrentSnackBar();
    pesan.showSnackBar(
      SnackBar(
        content: Text('${v.nama} dihapus.'),
        duration: kDurasiUrungkan,
        // SnackBar dengan aksi tidak hilang sendiri bila aksesibilitas aktif;
        // tetap tutup setelah 4 detik seperti hapus permanennya.
        persist: false,
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () => garasi.urungkan(v.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final garasi = context.watch<GarasiProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    Widget isi;
    if (!garasi.sudahDimuat && garasi.memuat) {
      isi = const Center(child: CircularProgressIndicator());
    } else if (garasi.daftar.isEmpty && garasi.galat == null) {
      isi = ListView(
        children: [
          const SizedBox(height: 80),
          const SegeraHadir(
            icon: AppIcons.garage,
            judul: 'Garasi masih kosong',
            isi: 'Tambahkan kendaraan supaya montir tahu motormu.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
            child: _TombolTambah(onTap: () => _bukaForm(context)),
          ),
        ],
      );
    } else {
      isi = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.md,
          AppSpace.pageMargin,
          AppSpace.lg,
        ),
        children: [
          if (garasi.galat != null) ...[
            ErrorBanner(pesan: garasi.galat!),
            const SizedBox(height: AppSpace.sm),
          ],
          if (garasi.daftar.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpace.xxs,
                bottom: AppSpace.sm,
              ),
              child: Row(
                children: [
                  Icon(
                    AppIcons.handSwipeLeft,
                    size: 16,
                    color: p.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Geser kartu ke kiri untuk menghapus',
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          for (final v in garasi.daftar) ...[
            Dismissible(
              key: ValueKey(v.id),
              direction: DismissDirection.endToStart,
              confirmDismiss: (_) => _konfirmasiHapus(context, v),
              onDismissed: (_) => _hapus(context, v),
              background: const _LatarHapus(),
              child: _KartuKendaraan(
                kendaraan: v,
                onTap: () => _bukaForm(context, awal: v),
                onPengingat: () => _bukaPengingat(context, v),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          const SizedBox(height: AppSpace.xs),
          _TombolTambah(onTap: () => _bukaForm(context)),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Garasi Saya')),
      body: RefreshIndicator(onRefresh: garasi.muat, child: isi),
    );
  }
}

class _TombolTambah extends StatelessWidget {
  const _TombolTambah({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(AppIcons.plus, size: 20),
      label: const Text('Tambah Kendaraan'),
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primary,
        side: BorderSide(color: p.brand),
        minimumSize: const Size.fromHeight(AppSpace.touchTarget),
      ),
    );
  }
}

/// Latar merah yang terlihat saat kartu digeser ke kiri.
class _LatarHapus extends StatelessWidget {
  const _LatarHapus();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: AppSpace.lg),
      decoration: BoxDecoration(
        color: p.danger,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(AppIcons.trash, color: Colors.white, size: 22),
          const SizedBox(height: AppSpace.xxs),
          Text('Hapus', style: text.labelSmall?.copyWith(color: Colors.white)),
        ],
      ),
    );
  }
}

class _KartuKendaraan extends StatelessWidget {
  const _KartuKendaraan({
    required this.kendaraan,
    required this.onTap,
    required this.onPengingat,
  });

  final Vehicle kendaraan;
  final VoidCallback onTap;
  final VoidCallback onPengingat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final v = kendaraan;
    final km = v.odometerTerakhir;
    const angkaTabular = [FontFeature.tabularFigures()];

    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: p.brandTint,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      v.type == VehicleType.mobil
                          ? AppIcons.car
                          : AppIcons.motorcycle,
                      size: 24,
                      color: p.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpace.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(v.nama, style: text.titleMedium),
                            Text(
                              v.plateNumber,
                              style: text.bodySmall?.copyWith(
                                fontFamily: kFontMono,
                                fontFeatures: angkaTabular,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          km == null
                              ? 'Belum ada catatan servis'
                              : 'Servis terakhir: ${formatKm(km)}',
                          style: text.bodySmall?.copyWith(
                            fontFeatures: angkaTabular,
                          ),
                        ),
                        const SizedBox(height: AppSpace.xxs),
                        Wrap(
                          spacing: 6,
                          runSpacing: AppSpace.xxs,
                          children: [
                            if (v.isPrimary)
                              const StatusChip(
                                label: 'Utama',
                                tone: ChipTone.navy,
                              ),
                            if (v.punyaJatahGratis)
                              StatusChip(
                                label: v.jatahLewatBatasKm
                                    ? 'Servis gratis: lewat batas km'
                                    : 'Servis gratis: sisa ${v.sisaServisGratis}',
                                tone: v.bisaServisGratis
                                    ? ChipTone.success
                                    : ChipTone.navy,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(AppIcons.caretRight, size: 22, color: p.textSecondary),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: p.border),
          BarisPengingat(kendaraan: v, onTap: onPengingat),
        ],
      ),
    );
  }
}
