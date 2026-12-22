import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../providers/servis_provider.dart';
import '../../../services/catalog_service.dart';
import '../../../services/order_service.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/status_chip.dart';
import 'booking_servis_screen.dart';
import 'kartu_kendaraan_servis.dart';

/// Memulai alur Servis Berkala dari layar 45. Provider dibuat di sini dan
/// dibagikan ke layar 40 & 14, jadi isian bertahan saat tombol kembali.
class PilihCaraServisScreen extends StatelessWidget {
  const PilihCaraServisScreen({super.key, required this.lokasi, this.alamat});

  final LatLng lokasi;
  final String? alamat;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ServisProvider(
        katalog: context.read<CatalogService>(),
        kendaraan: context.read<VehicleService>(),
        pesanan: context.read<OrderService>(),
        lokasi: lokasi,
        alamat: alamat,
      )..muat(),
      child: const _PilihCara(),
    );
  }
}

/// Membuka form Booking yang sudah terisi dari pesanan lama ("Pilih Mitra
/// Lain" setelah ditolak, atau "Pesan Lagi" dari Riwayat).
class UlangiServisScreen extends StatelessWidget {
  const UlangiServisScreen({super.key, required this.lama});

  final Order lama;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ServisProvider.dariPesanan(
        katalog: context.read<CatalogService>(),
        kendaraan: context.read<VehicleService>(),
        pesanan: context.read<OrderService>(),
        lama: lama,
      )..muat(),
      child: const BookingServisScreen(),
    );
  }
}

class _PilihCara extends StatelessWidget {
  const _PilihCara();

  Future<void> _bukaBooking(BuildContext context) async {
    final servis = context.read<ServisProvider>();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: servis,
          child: const BookingServisScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final servis = context.watch<ServisProvider>();
    final text = Theme.of(context).textTheme;
    final punyaJatah = (servis.kendaraan?.sisaServisGratis ?? 0) > 0;

    final dealer = _KartuDealer(sisaJatah: punyaJatah ? _sisa(servis) : null);
    final montir = _KartuMontir(
      hargaMulai: servis.hargaMulai,
      onTap: () => _bukaBooking(context),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Servis Berkala')),
      body: servis.memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpace.pageMargin),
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
                const KartuKendaraanServis(),
                const SizedBox(height: AppSpace.lg),
                Text('Mau diservis oleh siapa?', style: text.titleLarge),
                const SizedBox(height: AppSpace.sm),
                // Punya jatah servis gratis → Dealer Resmi lebih dulu.
                if (punyaJatah) ...[
                  dealer,
                  const SizedBox(height: AppSpace.sm),
                  montir,
                ] else ...[
                  montir,
                  const SizedBox(height: AppSpace.sm),
                  dealer,
                ],
              ],
            ),
    );
  }

  static int _sisa(ServisProvider s) => s.kendaraan!.sisaServisGratis;
}

class _KartuMontir extends StatelessWidget {
  const _KartuMontir({required this.hargaMulai, required this.onTap});

  final int? hargaMulai;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Ikon(AppIcons.toolbox, latar: p.brandTint, warna: p.primary),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    'Montir & Bengkel MontirGo',
                    style: text.titleMedium,
                  ),
                ),
                Icon(AppIcons.caretRight, size: 20, color: p.textSecondary),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Montir terverifikasi datang ke lokasimu, kamu pilih sendiri '
              'orangnya.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpace.sm),
            _Poin(
              hargaMulai == null
                  ? 'Harga paket sama untuk semua mitra'
                  : 'Paket mulai ${formatRupiah(hargaMulai!)}',
            ),
            const _Poin('Pilih hari dan jamnya sendiri'),
            const _Poin('Bisa bayar tunai atau digital'),
          ],
        ),
      ),
    );
  }
}

/// Dealer Resmi dibangun di milestone berikutnya: kartu tampil nonaktif
/// dengan penjelasan, tidak bisa ditekan.
class _KartuDealer extends StatelessWidget {
  const _KartuDealer({required this.sisaJatah});

  /// Sisa jatah servis gratis; null bila kendaraan tidak punya jatah.
  final int? sisaJatah;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      enabled: false,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: p.surfaceSubtle,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Ikon(AppIcons.storefront, latar: p.navyTint, warna: p.navy),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Dealer Resmi', style: text.titleMedium),
                      const SizedBox(height: AppSpace.xxs),
                      Wrap(
                        spacing: AppSpace.xs,
                        runSpacing: AppSpace.xxs,
                        children: [
                          const StatusChip(
                            label: 'Segera hadir',
                            tone: ChipTone.navy,
                          ),
                          if (sisaJatah != null)
                            const StatusChip(
                              label: 'Pakai jatah gratis',
                              tone: ChipTone.success,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              sisaJatah == null
                  ? 'Servis di dealer resmi merek kendaraanmu. Booking lewat '
                        'MontirGo belum dibuka.'
                  : 'Kendaraan ini masih punya $sisaJatah servis gratis di '
                        'dealer. Booking lewat MontirGo belum dibuka, jadi '
                        'hubungi dealermu langsung untuk memakainya.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ikon extends StatelessWidget {
  const _Ikon(this.ikon, {required this.latar, required this.warna});

  final IconData ikon;
  final Color latar;
  final Color warna;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: latar,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Icon(ikon, size: 24, color: warna),
  );
}

class _Poin extends StatelessWidget {
  const _Poin(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(AppIcons.checkCircle, size: 18, color: p.brand),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(teks, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
