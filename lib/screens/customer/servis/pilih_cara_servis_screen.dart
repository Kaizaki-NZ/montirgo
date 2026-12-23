import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/mitra_favorit.dart';
import '../../../models/order.dart';
import '../../../models/vehicle.dart';
import '../../../providers/servis_provider.dart';
import '../../../providers/tiket_dealer_provider.dart';
import '../../../services/catalog_service.dart';
import '../../../services/order_service.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/status_chip.dart';
import '../dealer/pilih_dealer_screen.dart';
import '../dealer/tiket_dealer_screen.dart';
import 'booking_servis_screen.dart';
import 'kartu_kendaraan_servis.dart';

/// Memulai alur Servis Berkala dari layar 45. Provider dibuat di sini dan
/// dibagikan ke layar 40 & 14, jadi isian bertahan saat tombol kembali.
class PilihCaraServisScreen extends StatelessWidget {
  const PilihCaraServisScreen({
    super.key,
    required this.lokasi,
    this.alamat,
    this.kendaraanId,
    this.paketId,
  });

  final LatLng lokasi;
  final String? alamat;

  /// Sudah terpilih bila datang dari Pengingat Servis (17).
  final String? kendaraanId;
  final String? paketId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ServisProvider(
        katalog: context.read<CatalogService>(),
        kendaraan: context.read<VehicleService>(),
        pesanan: context.read<OrderService>(),
        lokasi: lokasi,
        alamat: alamat,
        idKendaraan: kendaraanId,
        idPaket: paketId,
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

/// Membuka form Booking dari daftar Mitra Favorit. Mitranya sudah jelas, jadi
/// layar 45 dilewati.
class PesanMitraFavoritScreen extends StatelessWidget {
  const PesanMitraFavoritScreen({
    super.key,
    required this.lokasi,
    required this.mitra,
    this.alamat,
  });

  final LatLng lokasi;
  final String? alamat;
  final MitraFavorit mitra;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ServisProvider(
        katalog: context.read<CatalogService>(),
        kendaraan: context.read<VehicleService>(),
        pesanan: context.read<OrderService>(),
        lokasi: lokasi,
        alamat: alamat,
        mitraDiminta: mitra,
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

  Future<void> _bukaDealer(BuildContext context, Vehicle kendaraan) async {
    final servis = context.read<ServisProvider>();
    final tiket = context.read<TiketDealerProvider>().untukKendaraan(
      kendaraan.id,
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => tiket != null
            ? TiketDealerScreen(booking: tiket)
            : PilihDealerScreen(
                kendaraan: kendaraan,
                lokasi: servis.lokasi,
                alamat: servis.alamat,
              ),
      ),
    );
    if (tiket != null) servis.muat(); // jatah gratisnya mungkin terpakai
  }

  @override
  Widget build(BuildContext context) {
    final servis = context.watch<ServisProvider>();
    final tiket = context.watch<TiketDealerProvider>();
    final text = Theme.of(context).textTheme;
    final kendaraan = servis.kendaraan;
    final bisaGratis = kendaraan?.bisaServisGratis ?? false;

    final dealer = _KartuDealer(
      kendaraan: kendaraan,
      sudahBooking: tiket.untukKendaraan(kendaraan?.id) != null,
      // Dealer dicari menurut merek, jadi kendaraannya harus ada dulu.
      onTap: kendaraan == null ? null : () => _bukaDealer(context, kendaraan),
    );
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
                // Jatah servis gratis bisa dipakai → Dealer Resmi lebih dulu.
                if (bisaGratis) ...[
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

/// Dealer Resmi (simulasi). Kendaraan yang sudah punya booking berjalan
/// langsung membuka tiketnya.
class _KartuDealer extends StatelessWidget {
  const _KartuDealer({
    required this.kendaraan,
    required this.sudahBooking,
    required this.onTap,
  });

  final Vehicle? kendaraan;
  final bool sudahBooking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final v = kendaraan;
    final bisaGratis = v?.bisaServisGratis ?? false;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: AppCard(
        onTap: onTap,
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
                      if (sudahBooking || bisaGratis) ...[
                        const SizedBox(height: AppSpace.xxs),
                        StatusChip(
                          label: sudahBooking
                              ? 'Sudah ada booking'
                              : 'Pakai jatah gratis',
                          tone: sudahBooking ? ChipTone.navy : ChipTone.success,
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(AppIcons.caretRight, size: 20, color: p.textSecondary),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              sudahBooking
                  ? 'Kendaraan ini sudah terjadwal di dealer. Ketuk untuk '
                        'membuka tiketnya.'
                  : 'Servis di dealer resmi merek kendaraanmu, cocok untuk '
                        'kendaraan baru atau yang masih garansi.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            if (!sudahBooking) ...[
              const SizedBox(height: AppSpace.sm),
              if (v != null && bisaGratis)
                _Poin(
                  'Jatah servis gratis: sisa ${v.sisaServisGratis} dari '
                  '${v.freeServiceTotal}',
                ),
              const _Poin('Datang ke dealer atau servis ke rumah'),
              const _Poin('Biaya dibayar langsung di dealer'),
            ],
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
