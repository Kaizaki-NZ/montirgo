import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/dealer.dart';
import '../../../models/vehicle.dart';
import '../../../providers/dealer_provider.dart';
import '../../../services/dealer_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/chip_pilihan.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/status_chip.dart';
import 'booking_dealer_screen.dart';

/// Layar 42 Pilih Dealer: dealer yang melayani merek kendaraan ini, terdekat
/// dulu. Provider dibuat di sini dan dibagikan ke layar 43.
class PilihDealerScreen extends StatelessWidget {
  const PilihDealerScreen({
    super.key,
    required this.kendaraan,
    required this.lokasi,
    this.alamat,
  });

  final Vehicle kendaraan;
  final LatLng lokasi;
  final String? alamat;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DealerProvider(
        context.read<DealerService>(),
        kendaraan: kendaraan,
        lokasi: lokasi,
        alamat: alamat,
      )..muat(),
      child: const _Isi(),
    );
  }
}

class _Isi extends StatelessWidget {
  const _Isi();

  void _pilih(BuildContext context, Dealer dealer) {
    final booking = context.read<DealerProvider>()..pilihDealer(dealer);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: booking,
          child: const BookingDealerScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<DealerProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = booking.daftar;

    return Scaffold(
      appBar: AppBar(title: const Text('Servis di Dealer Resmi')),
      body: RefreshIndicator(
        onRefresh: booking.muat,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            _KartuKendaraan(booking.kendaraan),
            if (booking.kendaraan.sisaServisGratis > 0) ...[
              const SizedBox(height: AppSpace.xs),
              _InfoJatah(booking.kendaraan),
            ],
            const SizedBox(height: AppSpace.md),
            if (booking.memuat)
              const Padding(
                padding: EdgeInsets.only(top: AppSpace.xl),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (booking.galat != null) ...[
              ErrorBanner(pesan: booking.galat!),
              const SizedBox(height: AppSpace.sm),
              OutlinedButton(
                onPressed: booking.muat,
                child: const Text('Coba Lagi'),
              ),
            ] else if (!booking.adaDealer)
              _Kosong(merek: booking.kendaraan.brand)
            else ...[
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: [
                  ChipPilihan(
                    label: 'Semua',
                    dipilih: booking.saringan == null,
                    onTap: () => booking.saring(null),
                  ),
                  for (final m in ModeDealer.values)
                    ChipPilihan(
                      label: m.label,
                      dipilih: booking.saringan == m,
                      onTap: () => booking.saring(m),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              if (daftar.isEmpty)
                Text(
                  'Belum ada dealer ${booking.kendaraan.brand} di dekatmu yang '
                  'melayani servis ke rumah.',
                  style: text.bodyMedium?.copyWith(color: p.textSecondary),
                ),
              for (final d in daftar) ...[
                _KartuDealer(dealer: d, onPilih: () => _pilih(context, d)),
                const SizedBox(height: AppSpace.sm),
              ],
              const SizedBox(height: AppSpace.xxs),
              Text(
                'Nama dealer adalah contoh untuk simulasi.',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kendaraan yang diservis: kartu navy seperti di Stitch 42.
class _KartuKendaraan extends StatelessWidget {
  const _KartuKendaraan(this.kendaraan);

  final Vehicle kendaraan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2A41),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              kendaraan.type == VehicleType.mobil
                  ? AppIcons.car
                  : AppIcons.motorcycle,
              size: 24,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kendaraan.nama,
                  style: text.titleMedium?.copyWith(color: Colors.white),
                ),
                Text(
                  kendaraan.plateNumber,
                  style: text.bodySmall?.copyWith(
                    color: Colors.white,
                    fontFamily: kFontMono,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Jatah servis gratis yang bisa dipakai, atau alasan tidak berlaku lagi.
class _InfoJatah extends StatelessWidget {
  const _InfoJatah(this.kendaraan);

  final Vehicle kendaraan;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final v = kendaraan;
    final batas = v.freeServiceMaxKm;
    final lewat = v.jatahLewatBatasKm;
    const tebal = TextStyle(fontWeight: FontWeight.w700);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: lewat ? p.navyTint : p.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: lewat ? p.border : p.brandBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            lewat ? AppIcons.info : AppIcons.ticket,
            size: 20,
            color: lewat ? p.navy : p.primary,
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: lewat
                    ? [
                        const TextSpan(
                          text: 'Jatah servis gratis tidak berlaku lagi. ',
                          style: tebal,
                        ),
                        TextSpan(
                          text:
                              'Batasnya ${formatKm(batas!)}, sedangkan servis '
                              'terakhir tercatat di '
                              '${formatKm(v.odometerTerakhir!)}. Kamu tetap '
                              'bisa memesan paket Reguler.',
                        ),
                      ]
                    : [
                        const TextSpan(text: 'Jatah servis gratis: '),
                        TextSpan(
                          text:
                              'servis ke-${v.freeServiceUsed + 1} dari '
                              '${v.freeServiceTotal}',
                          style: tebal,
                        ),
                        TextSpan(
                          text: batas == null
                              ? ', gratis jasa.'
                              : ', gratis jasa sampai ${formatKm(batas)}.',
                        ),
                      ],
              ),
              style: text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuDealer extends StatelessWidget {
  const _KartuDealer({required this.dealer, required this.onPilih});

  final Dealer dealer;
  final VoidCallback onPilih;

  /// "Besok 09.00", atau "Kam, 24 Des • 09.00" bila lebih jauh.
  static String _teksSlot(DateTime slot) {
    final w = keWib(slot), n = keWib(clock.now());
    final selisih = DateTime(
      w.year,
      w.month,
      w.day,
    ).difference(DateTime(n.year, n.month, n.day)).inDays;
    return switch (selisih) {
      0 => 'Hari ini ${formatJam(w)}',
      1 => 'Besok ${formatJam(w)}',
      _ => formatJadwal(w),
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final d = dealer;
    final jarak = d.jarakKm;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: p.navyTint,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(AppIcons.storefront, size: 24, color: p.navy),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.nama, style: text.titleMedium),
                    Text('Dealer resmi ${d.merek}', style: text.bodySmall),
                    Row(
                      children: [
                        Icon(AppIconsFill.star, size: 16, color: p.brand),
                        Flexible(
                          child: Text(
                            ' ${formatRating(d.rating)}'
                            '${jarak == null ? '' : ' • ${formatJarak(jarak)}'}',
                            style: text.bodySmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, AppSpace.touchTarget),
                ),
                onPressed: onPilih,
                child: Text('Pilih', semanticsLabel: 'Pilih ${d.nama}'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xxs,
            children: [
              StatusChip(label: ModeDealer.diDealer.label, tone: ChipTone.navy),
              if (d.bisaKeRumah) StatusChip(label: ModeDealer.keRumah.label),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Icon(AppIcons.clock, size: 16, color: p.textSecondary),
              const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: Text(
                  d.slotTerdekat == null
                      ? 'Jadwal seminggu ke depan penuh'
                      : 'Slot terdekat: ${_teksSlot(d.slotTerdekat!)}',
                  style: text.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Kosong extends StatelessWidget {
  const _Kosong({required this.merek});

  final String merek;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(
        children: [
          const IconTile(
            icon: AppIcons.storefront,
            size: 96,
            tone: IconTileTone.navy,
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Belum ada dealer $merek',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Kamu tetap bisa servis lewat montir dan bengkel MontirGo.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Pilih Cara Lain'),
          ),
        ],
      ),
    );
  }
}
