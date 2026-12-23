import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/mitra_favorit.dart';
import '../../models/profile.dart';
import '../../providers/favorit_provider.dart';
import '../../providers/lokasi_provider.dart';
import '../../providers/pesanan_aktif_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/tombol_favorit.dart';
import 'pilih_lokasi_screen.dart';
import 'servis/pilih_cara_servis_screen.dart';

/// Daftar Mitra Favorit, dibuka dari tab Akun. Tidak ada di Stitch; isinya
/// mitra yang hatinya ditekan di layar 14 dan 16.
class MitraFavoritScreen extends StatefulWidget {
  const MitraFavoritScreen({super.key});

  @override
  State<MitraFavoritScreen> createState() => _MitraFavoritScreenState();
}

class _MitraFavoritScreenState extends State<MitraFavoritScreen> {
  @override
  void initState() {
    super.initState();
    // Microtask: muat() bisa memberi tahu pendengar, dan ini di tengah build.
    Future.microtask(context.read<FavoritProvider>().muat);
  }

  Future<void> _pesan(MitraFavorit mitra) async {
    final lokasi = context.read<LokasiProvider>();
    final aktif = context.read<PesananAktifProvider>();
    final favorit = context.read<FavoritProvider>();
    final navigator = Navigator.of(context);
    if (lokasi.posisi == null) {
      final hasil = await navigator.push<LokasiTerpilih>(
        MaterialPageRoute(builder: (_) => const PilihLokasiScreen()),
      );
      if (hasil == null) return;
      await lokasi.pilihManual(hasil.titik, alamat: hasil.alamat);
    }
    final posisi = lokasi.posisi;
    if (posisi == null || !mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => PesanMitraFavoritScreen(
          lokasi: posisi,
          alamat: lokasi.alamat,
          mitra: mitra,
        ),
      ),
    );
    aktif.muat();
    favorit.muat(); // hati di layar Pilih Mitra mungkin berubah
  }

  @override
  Widget build(BuildContext context) {
    final favorit = context.watch<FavoritProvider>();
    final text = Theme.of(context).textTheme;
    final daftar = favorit.daftar;
    final galat = favorit.galat;

    return Scaffold(
      appBar: AppBar(title: const Text('Mitra Favorit')),
      body: daftar == null && galat == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: favorit.muat,
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                children: [
                  if (galat != null) ...[
                    ErrorBanner(pesan: galat),
                    const SizedBox(height: AppSpace.sm),
                    OutlinedButton(
                      onPressed: favorit.muat,
                      child: const Text('Coba Lagi'),
                    ),
                    const SizedBox(height: AppSpace.md),
                  ],
                  if (daftar != null && daftar.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpace.xl),
                      child: SegeraHadir(
                        icon: AppIcons.heart,
                        judul: 'Belum ada mitra favorit',
                        isi:
                            'Tekan ikon hati di Riwayat pesanan atau saat '
                            'memilih mitra Servis Berkala.',
                      ),
                    )
                  else if (daftar != null) ...[
                    for (final m in daftar) ...[
                      _KartuFavorit(mitra: m, onPesan: () => _pesan(m)),
                      const SizedBox(height: AppSpace.sm),
                    ],
                    Text(
                      'Mitra favorit bisa dipilih langsung untuk Servis '
                      'Berkala. Darurat dan Derek tetap dikirim ke mitra '
                      'terdekat supaya cepat ditangani.',
                      style: text.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _KartuFavorit extends StatelessWidget {
  const _KartuFavorit({required this.mitra, required this.onPesan});

  final MitraFavorit mitra;
  final VoidCallback onPesan;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final m = mitra;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: p.navyTint,
                child: Text(
                  inisial(m.nama),
                  style: text.titleMedium?.copyWith(color: p.navy),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.nama, style: text.titleMedium),
                    const SizedBox(height: AppSpace.xxs),
                    Wrap(
                      spacing: AppSpace.xs,
                      runSpacing: AppSpace.xxs,
                      children: [
                        StatusChip(label: m.tipe.label, tone: ChipTone.navy),
                        if (m.tersedia)
                          const StatusChip(
                            label: 'Online',
                            tone: ChipTone.success,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Row(
                      children: [
                        if (m.jumlahUlasan > 0) ...[
                          Icon(AppIconsFill.star, size: 16, color: p.brand),
                          const SizedBox(width: AppSpace.xxs),
                        ],
                        Flexible(
                          child: Text(
                            m.jumlahUlasan > 0
                                ? '${formatRating(m.rating)} '
                                      '(${m.jumlahUlasan} ulasan)'
                                : 'Belum ada ulasan',
                            style: text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              TombolFavorit(mitraId: m.id, nama: m.nama),
            ],
          ),
          if (m.tipe != PartnerType.towing) ...[
            const SizedBox(height: AppSpace.sm),
            OutlinedButton(
              onPressed: m.bisaDipesan ? onPesan : null,
              child: Text(
                m.bisaDipesan ? 'Pesan Servis Berkala' : 'Sedang offline',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
