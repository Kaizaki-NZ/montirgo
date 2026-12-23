import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/baris_menu.dart';
import '../../widgets/konfirmasi_keluar.dart';
import '../../widgets/logo_montirgo.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/ulangi_pendaftaran.dart';
import '../customer/alamat_tersimpan_screen.dart';
import '../customer/kontak_darurat_screen.dart';
import '../customer/mitra_favorit_screen.dart';
import '../partner/layanan_tarif_screen.dart';
import 'pengaturan_screen.dart';

/// Tab Akun: layar 11 (pelanggan) dan 12 (mitra, header navy).
class AkunScreen extends StatelessWidget {
  const AkunScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final profil = context.watch<AuthProvider>().profile;
    if (profil == null) return const SizedBox.shrink();
    final mitra = profil.role == UserRole.partner;

    void buka(Widget layar) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => layar));

    final daftar = ListView(
      padding: const EdgeInsets.all(AppSpace.pageMargin),
      children: [
        if (!mitra) ...[
          _KartuProfil(profil: profil),
          const SizedBox(height: AppSpace.md),
          KelompokMenu(
            judul: 'Layanan & Pembayaran',
            isi: [
              BarisMenu(
                ikon: AppIcons.heart,
                judul: 'Mitra Favorit',
                onTap: () => buka(const MitraFavoritScreen()),
              ),
              BarisMenu(
                ikon: AppIcons.mapPin,
                judul: 'Alamat Tersimpan',
                onTap: () => buka(const AlamatTersimpanScreen()),
              ),
              BarisMenu(
                ikon: AppIcons.addressBook,
                judul: 'Kontak Darurat',
                keterangan: 'Untuk tombol SOS',
                onTap: () => buka(const KontakDaruratScreen()),
              ),
              const BarisMenu(
                ikon: AppIcons.wallet,
                judul: 'Metode Pembayaran',
                keterangan: 'Dipilih saat memesan',
                nilai: 'Tunai / Digital',
              ),
            ],
          ),
        ] else
          KelompokMenu(
            judul: 'Usaha',
            isi: [
              BarisMenu(
                ikon: AppIcons.wrench,
                judul: 'Layanan & Tarif',
                keterangan: 'Layanan, kendaraan, dan radius kerja',
                onTap: () => bukaLayananTarif(context, profil),
              ),
              BarisMenu(
                ikon: AppIcons.mapTrifold,
                judul: 'Radius Layanan',
                nilai: '${profil.serviceRadiusKm} km',
              ),
              BarisMenu(
                ikon: AppIcons.motorcycle,
                judul: 'Jenis Kendaraan Dilayani',
                nilai: profil.vehicleTypes.map((v) => v.label).join(', '),
              ),
              BarisMenu(
                ikon: AppIcons.star,
                judul: 'Ulasan Pelanggan',
                nilai: profil.ratingCount == 0
                    ? 'Belum ada ulasan'
                    : '${formatRating(profil.ratingAvg)} dari '
                          '${profil.ratingCount} ulasan',
              ),
            ],
          ),
        KelompokMenu(
          judul: 'Pengaturan',
          isi: [
            BarisMenu(
              ikon: AppIcons.gearSix,
              judul: 'Pengaturan',
              keterangan: 'Tema, izin, privasi, dan hapus akun',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PengaturanScreen(),
                ),
              ),
            ),
          ],
        ),
        KelompokMenu(
          judul: 'Lainnya',
          isi: [
            BarisMenu(
              ikon: AppIcons.info,
              judul: 'Tentang MontirGo',
              nilai: 'versi $kVersiAplikasi',
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'MontirGo',
                applicationVersion: 'Versi $kVersiAplikasi',
                applicationIcon: const LogoMontirGo(tinggi: 48),
                children: const [
                  Text(
                    'Montir darurat, servis berkala, dan derek dalam satu '
                    'aplikasi. Peta © OpenStreetMap contributors.',
                  ),
                ],
              ),
            ),
          ],
        ),
        // Akun Demo Mitra Baru yang sudah disetujui (masih masa percobaan).
        if (kShowDemoTools && mitra && profil.isDemo && profil.isProbation)
          KelompokMenu(
            judul: 'Alat Demo',
            isi: [
              BarisMenu(
                ikon: AppIcons.arrowCounterClockwise,
                judul: 'Ulangi Pendaftaran',
                keterangan: 'Kembali ke langkah Dokumen',
                onTap: () => ulangiPendaftaranDemo(context),
              ),
            ],
          ),
        const SizedBox(height: AppSpace.xs),
        OutlinedButton.icon(
          onPressed: () => konfirmasiKeluar(context),
          icon: const Icon(AppIcons.signOut),
          label: const Text('Keluar'),
          style: OutlinedButton.styleFrom(
            foregroundColor: p.danger,
            side: BorderSide(color: p.danger),
          ),
        ),
      ],
    );

    if (!mitra) {
      return Scaffold(
        appBar: AppBar(title: const Text('Akun')),
        body: daftar,
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // header navy: ikon status bar terang
      child: Scaffold(
        body: Column(
          children: [
            _HeaderMitra(profil: profil),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: daftar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuProfil extends StatelessWidget {
  const _KartuProfil({required this.profil});

  final Profile profil;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppPalette.light.navy,
            child: Text(
              inisial(profil.fullName),
              style: text.titleLarge?.copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(profil.fullName, style: text.titleMedium),
                if (profil.phone != null)
                  Text(profil.phone!, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderMitra extends StatelessWidget {
  const _HeaderMitra({required this.profil});

  final Profile profil;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final putihRedup = Colors.white.withValues(alpha: 0.8);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppPalette.light.navy,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.xl),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.md,
            AppSpace.pageMargin,
            AppSpace.lg,
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: Colors.white.withValues(alpha: 0.15),
                child: Text(
                  inisial(profil.fullName),
                  style: text.headlineSmall?.copyWith(color: Colors.white),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpace.xs,
                      runSpacing: AppSpace.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          profil.fullName,
                          style: text.titleMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        if (profil.partnerType != null)
                          StatusChip(label: profil.partnerType!.label),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Row(
                      children: [
                        Icon(AppIconsFill.star, size: 14, color: p.brand),
                        const SizedBox(width: AppSpace.xxs),
                        Flexible(
                          child: Text(
                            [
                              profil.ratingCount == 0
                                  ? 'Belum ada ulasan'
                                  : formatRating(profil.ratingAvg),
                              ?profil.phone,
                            ].join(' • '),
                            style: text.bodySmall?.copyWith(color: putihRedup),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
