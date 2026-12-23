import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/service_package.dart';
import '../../models/vehicle.dart';
import '../../providers/mitra_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/baris_bayar_mitra.dart';
import '../../widgets/chip_layanan.dart';
import '../../widgets/dialog_batal.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/status_chip.dart';
import 'order_aktif_mitra_screen.dart';

/// Beranda Mitra (layar 8, dan 27 saat offline): toggle Siap Terima Order
/// selalu terlihat, lalu order aktif atau order masuk.
class BerandaMitraScreen extends StatelessWidget {
  const BerandaMitraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mitra = context.watch<MitraProvider>();
    final profil = mitra.profil;
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final aktif = mitra.aktif;
    final masuk = mitra.orderMasuk;
    final permintaan = mitra.permintaanServis;
    final terjadwal = mitra.terjadwal;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: mitra.segarkanAktif,
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.pageMargin),
            children: [
              Text('Halo, ${profil.firstName}', style: text.headlineSmall),
              const SizedBox(height: AppSpace.xxs),
              Row(
                children: [
                  Text(
                    'Mitra ${profil.partnerType?.label ?? ''}',
                    style: text.bodyMedium?.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Icon(AppIconsFill.star, size: 16, color: p.brand),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      profil.ratingCount == 0
                          ? 'Belum ada ulasan'
                          : '${formatRating(profil.ratingAvg)} '
                                '(${profil.ratingCount} ulasan)',
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              _KartuToggle(mitra: mitra),
              if (mitra.galat != null) ...[
                const SizedBox(height: AppSpace.sm),
                ErrorBanner(pesan: mitra.galat!),
              ],
              if (mitra.butuhLokasi && (mitra.online || aktif != null)) ...[
                const SizedBox(height: AppSpace.sm),
                _KartuLokasi(mitra: mitra),
              ],
              const SizedBox(height: AppSpace.lg),
              if (permintaan.isNotEmpty) ...[
                Text('Permintaan Servis Berkala', style: text.titleMedium),
                const SizedBox(height: AppSpace.sm),
                for (final o in permintaan) ...[
                  _KartuPermintaanServis(order: o),
                  const SizedBox(height: AppSpace.sm),
                ],
                const SizedBox(height: AppSpace.sm),
              ],
              if (mitra.memuat)
                const Center(child: CircularProgressIndicator())
              else if (aktif != null)
                _KartuOrderAktif(order: aktif)
              else if (!mitra.online)
                _Offline(mitra: mitra)
              else if (mitra.butuhLokasi)
                const SizedBox.shrink() // kartu lokasi sudah menjelaskan
              else if (masuk.isEmpty)
                const _MenungguOrder()
              else ...[
                Text('Order Masuk', style: text.titleMedium),
                const SizedBox(height: AppSpace.sm),
                for (final m in masuk) ...[
                  _KartuOrderMasuk(masuk: m),
                  const SizedBox(height: AppSpace.sm),
                ],
              ],
              if (terjadwal.isNotEmpty) ...[
                const SizedBox(height: AppSpace.lg),
                Text('Jadwal Servis', style: text.titleMedium),
                const SizedBox(height: AppSpace.sm),
                for (final o in terjadwal) ...[
                  _KartuTerjadwal(order: o),
                  const SizedBox(height: AppSpace.sm),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _KartuToggle extends StatelessWidget {
  const _KartuToggle({required this.mitra});

  final MitraProvider mitra;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      isActive: mitra.online,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Siap Terima Order', style: text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  mitra.online
                      ? 'Kamu online. Order dalam radius '
                            '${mitra.profil.serviceRadiusKm} km muncul di sini.'
                      : 'Kamu offline. Order baru tidak akan masuk.',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          if (mitra.mengubahOnline)
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else
            Switch(
              value: mitra.online,
              activeTrackColor: p.brand,
              onChanged: mitra.aturOnline,
            ),
        ],
      ),
    );
  }
}

/// Tanpa lokasi, order tidak bisa dicocokkan dengan radius kerja dan
/// pelanggan tidak melihat posisi mitra. Jadi diminta di sini, bukan didiamkan.
class _KartuLokasi extends StatelessWidget {
  const _KartuLokasi({required this.mitra});

  final MitraProvider mitra;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final gpsMati = mitra.izinLokasi == IzinLokasi.gpsMati;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(AppIcons.mapPin, color: p.danger),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gpsMati
                          ? 'GPS kamu sedang mati'
                          : 'Izin lokasi belum ada',
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Order di sekitarmu baru muncul setelah lokasimu aktif, '
                      'dan pelanggan bisa melihatmu di jalan.',
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          PrimaryButton(
            label: switch (mitra.izinLokasi) {
              IzinLokasi.gpsMati => 'Nyalakan GPS',
              IzinLokasi.ditolakPermanen => 'Buka Pengaturan',
              _ => 'Izinkan Akses Lokasi',
            },
            onPressed: mitra.aturLokasi,
          ),
        ],
      ),
    );
  }
}

/// Layar 27: state kosong yang menjelaskan akibat offline.
class _Offline extends StatelessWidget {
  const _Offline({required this.mitra});

  final MitraProvider mitra;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const SizedBox(height: AppSpace.lg),
        const IconTile(icon: AppIcons.power, size: 96, tone: IconTileTone.navy),
        const SizedBox(height: AppSpace.md),
        Text('Kamu sedang offline', style: text.titleMedium),
        const SizedBox(height: AppSpace.xxs),
        Text(
          'Pelanggan di sekitarmu tidak bisa menemukanmu. Nyalakan Siap '
          'Terima Order saat kamu siap berangkat.',
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: AppSpace.lg),
        PrimaryButton(
          label: 'Mulai Terima Order',
          icon: AppIcons.power,
          isLoading: mitra.mengubahOnline,
          onPressed: () => mitra.aturOnline(true),
        ),
      ],
    );
  }
}

class _MenungguOrder extends StatelessWidget {
  const _MenungguOrder();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const SizedBox(height: AppSpace.lg),
        const IconTile(icon: AppIcons.clockCountdown, size: 96),
        const SizedBox(height: AppSpace.md),
        Text('Menunggu order masuk…', style: text.titleMedium),
        const SizedBox(height: AppSpace.xxs),
        Text(
          'Biarkan aplikasi tetap terbuka. Order baru muncul otomatis dan '
          'HP bergetar.',
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: p.textSecondary),
        ),
      ],
    );
  }
}

class _KartuOrderAktif extends StatelessWidget {
  const _KartuOrderAktif({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      isActive: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wrap: chip turun ke baris baru bila layar sempit.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xxs,
              children: [
                Text('Order Aktif', style: text.titleMedium),
                StatusChip(label: order.labelStatus, tone: ChipTone.navy),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(order.judul, style: text.titleSmall),
          Text(
            [
              order.relasi.namaPelanggan,
              order.pickupAddress,
            ].whereType<String>().join(' • '),
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          PrimaryButton(
            label: 'Buka Order Aktif',
            icon: AppIcons.arrowRight,
            onPressed: () => bukaOrderAktif(context, order),
          ),
        ],
      ),
    );
  }
}

/// Servis Berkala yang sudah diterima: kapan, apa, di mana. Ketuk = detail.
class _KartuTerjadwal extends StatelessWidget {
  const _KartuTerjadwal({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = order;
    return AppCard(
      onTap: () => bukaOrderAktif(context, o),
      child: Row(
        children: [
          Icon(AppIcons.calendarCheck, size: 24, color: p.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.scheduledAt == null
                      ? 'Jadwal belum diisi'
                      : formatJadwal(o.scheduledAt!),
                  style: text.titleSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  [
                    o.judul,
                    o.relasi.namaKendaraan,
                    o.relasi.namaPelanggan,
                  ].whereType<String>().join(' • '),
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          Icon(AppIcons.caretRight, size: 20, color: p.textSecondary),
        ],
      ),
    );
  }
}

/// Permintaan Servis Berkala dari pelanggan yang memilih mitra ini. Tidak
/// berhitung mundur 30 detik: batasnya 2 jam sejak dikirim.
class _KartuPermintaanServis extends StatelessWidget {
  const _KartuPermintaanServis({required this.order});

  final Order order;

  void _pesan(BuildContext context, String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _terima(BuildContext context) async {
    final galat = await context.read<MitraProvider>().terima(order);
    if (!context.mounted) return;
    final jadwal = order.scheduledAt;
    _pesan(
      context,
      galat ??
          'Servis terjadwal'
              '${jadwal == null ? '' : ' ${formatJadwal(jadwal)}'}. '
              'Pelanggan sudah diberi tahu.',
    );
  }

  Future<void> _tolak(BuildContext context) async {
    final mitra = context.read<MitraProvider>();
    final alasan = await tampilkanDialogBatal(
      context,
      judul: 'Tolak permintaan ini?',
      isi:
          'Pelanggan diminta memilih mitra lain dan melihat alasanmu. Pilih '
          'alasannya:',
      daftarAlasan: alasanTolakServis,
      labelTidak: 'Tidak Jadi',
      labelYa: 'Ya, Tolak',
    );
    if (alasan == null) return;
    final galat = await mitra.tolakServis(order, alasan);
    if (context.mounted && galat != null) _pesan(context, galat);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final mitra = context.watch<MitraProvider>();
    final o = order;
    final pendapatan = o.estimasiPendapatanMitra;
    final batas = o.searchExpiresAt;
    final memproses = mitra.menerimaId == o.id;
    final angka = const [FontFeature.tabularFigures()];

    return AppCard(
      isActive: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wrap: batas jawab turun ke baris baru bila teks HP besar.
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChipLayanan(o.serviceType),
              if (batas != null)
                Text(
                  'Jawab sebelum ${formatJam(batas)}',
                  style: text.titleSmall?.copyWith(fontFeatures: angka),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            [
              o.judul,
              o.namaKendaraan ?? o.jenisKendaraan?.label,
            ].whereType<String>().join(' • '),
            style: text.titleMedium?.copyWith(color: p.navy),
          ),
          if (o.scheduledAt != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Row(
              children: [
                Icon(AppIcons.calendarCheck, size: 18, color: p.navy),
                const SizedBox(width: AppSpace.xxs),
                Expanded(
                  child: Text(
                    formatJadwal(o.scheduledAt!),
                    style: text.titleSmall?.copyWith(fontFeatures: angka),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          Text(
            'Estimasi pendapatanmu',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          Text(
            pendapatan == null ? '-' : formatRupiah(pendapatan),
            style: text.headlineSmall?.copyWith(fontFeatures: angka),
          ),
          Text(
            'Sudah dipotong biaya aplikasi 10%',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.sm),
          BarisBayarMitra(order: o),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Icon(AppIcons.mapPin, size: 18, color: p.textSecondary),
              const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: Text(
                  [
                    if (o.distanceKm != null)
                      '${formatJarak(o.distanceKm!)} dari kamu',
                    ?o.pickupAddress,
                  ].join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: p.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: memproses ? null : () => _tolak(context),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: 'Terima Jadwal',
                  icon: AppIcons.check,
                  isLoading: memproses,
                  loadingLabel: 'Menyimpan…',
                  onPressed: () => _terima(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kartu order masuk: jenis layanan, jarak, estimasi pendapatan paling
/// menonjol, lalu Terima/Tolak dengan hitung mundur (MASTER.md bagian 8).
class _KartuOrderMasuk extends StatelessWidget {
  const _KartuOrderMasuk({required this.masuk});

  final OrderMasuk masuk;

  Future<void> _terima(BuildContext context) async {
    final mitra = context.read<MitraProvider>();
    final galat = await mitra.terima(masuk.order);
    if (!context.mounted) return;
    if (galat != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(galat)));
      return;
    }
    final aktif = mitra.aktif;
    if (aktif != null) await bukaOrderAktif(context, aktif);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final mitra = context.watch<MitraProvider>();
    final o = masuk.order;
    final darurat = o.serviceType == ServiceType.emergency;
    final pendapatan = o.estimasiPendapatanMitra;
    final sisa = masuk.sisa;
    final menerima = mitra.menerimaId == o.id;

    return AppCard(
      isActive: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusChip(
                label: o.serviceType.label,
                tone: darurat ? ChipTone.danger : ChipTone.navy,
                icon: darurat
                    ? AppIconsFill.siren
                    : o.derek
                    ? AppIcons.truck
                    : AppIcons.wrench,
              ),
              const Spacer(),
              Icon(AppIcons.timer, size: 18, color: p.navy),
              const SizedBox(width: 4),
              Text(
                formatSisa(sisa),
                style: text.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            o.judulLengkap,
            style: text.titleMedium?.copyWith(color: p.navy),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Estimasi pendapatanmu',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          Text(
            pendapatan == null ? '-' : formatRupiah(pendapatan),
            style: text.headlineSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            'Sudah dipotong biaya aplikasi 10%',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.sm),
          BarisBayarMitra(order: o),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Icon(AppIcons.mapPin, size: 18, color: p.textSecondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  [
                    if (masuk.jarakKm != null)
                      '${formatJarak(masuk.jarakKm!)} dari kamu',
                    ?o.pickupAddress,
                  ].join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: p.textSecondary),
                ),
              ),
            ],
          ),
          if (o.titikTujuan != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Row(
              children: [
                Icon(AppIcons.flag, size: 18, color: p.textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    [
                      if (o.distanceKm != null)
                        'Antar ±${formatJarak(o.distanceKm!)}',
                      o.dropoffAddress ?? 'Titik tujuan di peta',
                    ].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(color: p.textSecondary),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value:
                  sisa.inMilliseconds / kHitungMundurOrderMasuk.inMilliseconds,
              minHeight: 4,
              color: p.brand,
              backgroundColor: p.border,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSpace.buttonHeight),
                  ),
                  onPressed: menerima ? null : () => mitra.tolak(o.id),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: 'Terima',
                  icon: AppIcons.check,
                  isLoading: menerima,
                  loadingLabel: 'Menerima…',
                  onPressed: () => _terima(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            'Order otomatis ditolak bila waktu habis.',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Ikon jenis kendaraan untuk kartu & peta.
IconData ikonKendaraan(VehicleType? jenis) =>
    jenis == VehicleType.mobil ? AppIcons.car : AppIcons.motorcycle;
