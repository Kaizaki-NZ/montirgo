import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/constants.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/service_package.dart';
import '../../../providers/lokasi_provider.dart';
import '../../../providers/servis_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/chip_pilihan.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/field_label.dart';
import '../pilih_lokasi_screen.dart';
import 'kartu_kendaraan_servis.dart';
import 'pilih_mitra_screen.dart';

/// Layar 40 Booking Servis Berkala: kendaraan, paket, jadwal, lokasi, dan
/// estimasi (harga paket + kunjungan). Berikutnya memilih mitra (layar 14).
class BookingServisScreen extends StatelessWidget {
  const BookingServisScreen({super.key});

  Future<void> _ubahLokasi(BuildContext context) async {
    final servis = context.read<ServisProvider>();
    final lokasi = context.read<LokasiProvider>();
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(builder: (_) => PilihLokasiScreen(awal: servis.lokasi)),
    );
    if (hasil == null) return;
    servis.ubahLokasi(hasil.titik, alamat: hasil.alamat);
    // Beranda ikut memakai titik baru, sama seperti form Darurat.
    await lokasi.pilihManual(hasil.titik, alamat: hasil.alamat);
  }

  Future<void> _pilihMitra(BuildContext context) async {
    final servis = context.read<ServisProvider>()..muatMitra();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: servis,
          child: const PilihMitraScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final servis = context.watch<ServisProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final tanggal = servis.tanggal;

    return Scaffold(
      appBar: AppBar(title: const Text('Servis Berkala')),
      body: servis.memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageMargin,
                AppSpace.md,
                AppSpace.pageMargin,
                AppSpace.lg,
              ),
              children: [
                if (servis.galatMuat != null) ...[
                  ErrorBanner(pesan: servis.galatMuat!),
                  const SizedBox(height: AppSpace.xs),
                  OutlinedButton(
                    onPressed: servis.muat,
                    child: const Text('Coba Lagi'),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
                const FieldLabel('Kendaraan', pertama: true),
                const KartuKendaraanServis(),
                if (servis.kendaraan != null) ...[
                  const FieldLabel('Pilih Paket'),
                  for (final pk in servis.daftarPaket) ...[
                    _PilihanPaket(
                      paket: pk,
                      dipilih: pk.id == servis.paket?.id,
                      onTap: () => servis.pilihPaket(pk),
                    ),
                    if (pk != servis.daftarPaket.last)
                      const SizedBox(height: AppSpace.xs),
                  ],
                ],
                const FieldLabel('Hari'),
                Wrap(
                  spacing: AppSpace.xs,
                  runSpacing: AppSpace.xs,
                  children: [
                    for (final t in servis.daftarTanggal)
                      ChipPilihan(
                        label: '${formatHari(t)} ${t.day}',
                        dipilih: t == tanggal,
                        onTap: () => servis.pilihTanggal(t),
                      ),
                  ],
                ),
                const FieldLabel('Jam mulai'),
                if (tanggal == null)
                  Text(
                    'Pilih hari dulu.',
                    style: text.bodyMedium?.copyWith(color: p.textSecondary),
                  )
                else
                  Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xs,
                    children: [
                      for (final j in servis.jamTersedia(tanggal))
                        ChipPilihan(
                          label: '${j.toString().padLeft(2, '0')}.00',
                          dipilih: j == servis.jam,
                          onTap: () => servis.pilihJam(j),
                        ),
                    ],
                  ),
                const FieldLabel('Lokasi Servis'),
                AppCard(
                  child: Row(
                    children: [
                      Icon(AppIconsFill.mapPin, size: 24, color: p.brand),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              servis.alamat ?? 'Titik lokasimu di peta',
                              style: text.titleSmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Mitra datang ke lokasi ini.',
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _ubahLokasi(context),
                        child: const Text('Ubah'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: servis.memuat
          ? null
          : BarBawah(
              child: _BarEstimasi(
                total: servis.estimasi,
                onPilihMitra: servis.siapPilihMitra
                    ? () => _pilihMitra(context)
                    : null,
              ),
            ),
    );
  }
}

/// Estimasi di kiri dan tombol di kanan (Stitch 40). Teks HP besar: ditumpuk,
/// supaya angka tidak terjepit dan bar tidak memenuhi layar.
class _BarEstimasi extends StatelessWidget {
  const _BarEstimasi({required this.total, required this.onPilihMitra});

  final int? total;
  final VoidCallback? onPilihMitra;

  @override
  Widget build(BuildContext context) {
    final teksBesar = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    final tombol = FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(132, AppSpace.buttonHeight),
      ),
      onPressed: onPilihMitra,
      child: const Text('Pilih Mitra'),
    );
    if (teksBesar) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Estimasi(total: total),
          const SizedBox(height: AppSpace.xs),
          tombol,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: _Estimasi(total: total)),
        const SizedBox(width: AppSpace.sm),
        tombol,
      ],
    );
  }
}

class _Estimasi extends StatelessWidget {
  const _Estimasi({required this.total});

  final int? total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (total == null) {
      return Text('Pilih paket untuk melihat estimasi.', style: text.bodySmall);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Estimasi', style: text.bodySmall),
        Text(
          formatRupiah(total!),
          style: text.titleLarge?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          'Termasuk kunjungan ${formatRupiah(kBiayaKunjunganServisBerkala)}',
          style: text.bodySmall,
        ),
      ],
    );
  }
}

/// Satu paket servis: nama + isi paket di kiri, harga di kanan.
class _PilihanPaket extends StatelessWidget {
  const _PilihanPaket({
    required this.paket,
    required this.dipilih,
    required this.onTap,
  });

  final ServicePackage paket;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: dipilih,
      button: true,
      child: AppCard(
        isActive: dipilih,
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              dipilih ? AppIconsFill.radioButton : AppIcons.circle,
              size: 22,
              color: dipilih ? p.brand : p.textSecondary,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(paket.namaKendala, style: text.titleSmall),
                  if (paket.description != null)
                    Text(paket.description!, style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(
              formatRupiah(paket.basePrice),
              style: text.titleSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
