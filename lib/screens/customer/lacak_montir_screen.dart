import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../providers/lacak_provider.dart';
import '../../providers/pesanan_aktif_provider.dart';
import '../../services/notification_service.dart';
import '../../services/order_service.dart';
import '../../widgets/dialog_batal.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/peta_osm.dart';
import '../../widgets/primary_button.dart';
import 'bayar_ulasan_screen.dart';
import 'darurat/mencari_montir_screen.dart';

/// Lacak Montir (layar 5): posisi montir live di peta dan status
/// Diterima → Menuju Lokasi → Dikerjakan → Selesai.
class LacakMontirScreen extends StatelessWidget {
  const LacakMontirScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LacakProvider(
        context.read<OrderService>(),
        context.read<NotificationService>(),
        order,
      ),
      child: const _Isi(),
    );
  }
}

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final _peta = MapController();
  late final _kamera = PemaskanKamera(_peta);
  bool _pindah = false;

  /// Pindah layar sesuai status: selesai → bayar, dicarikan ulang → Mencari.
  void _ikutiStatus(Order o) {
    if (_pindah) return;
    final Widget? tujuan = switch (o.status) {
      OrderStatus.completed => BayarUlasanScreen(order: o),
      OrderStatus.searching => MencariMontirScreen(order: o),
      _ => null,
    };
    if (tujuan == null) return;
    _pindah = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => tujuan));
    });
  }

  Future<void> _batalkan(LacakProvider lacak) async {
    final alasan = await tampilkanDialogBatal(
      context,
      isi:
          'Montir yang sudah menerima pesananmu akan diberi tahu. Kamu tidak '
          'dikenai biaya. Pilih alasannya:',
      daftarAlasan: alasanBatalDitangani,
    );
    if (alasan == null) return;
    await lacak.batalkan(alasan);
  }

  @override
  Widget build(BuildContext context) {
    final lacak = context.watch<LacakProvider>();
    final o = lacak.order;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PesananAktifProvider>().perbarui(o);
    });
    _ikutiStatus(o);

    if (o.status == OrderStatus.cancelled) return _Dibatalkan(order: o);

    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final pelanggan = LatLng(o.pickupLat, o.pickupLng);
    final mitra = lacak.posisiMitra;
    _kamera.ikuti(pelanggan, mitra);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, ukuran) {
          final tinggiPeta = ukuran.maxHeight * 0.48;
          return SizedBox.expand(
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: tinggiPeta,
                  child: PetaOsm(
                    controller: _peta,
                    pusatAwal: pelanggan,
                    zoomAwal: 15,
                    tampilkanAtribusi: false,
                    penanda: [
                      penandaTujuan(context, pelanggan),
                      if (mitra != null) penandaMitra(context, mitra),
                    ],
                  ),
                ),
                Positioned(
                  top: tinggiPeta - 52,
                  right: AppSpace.sm,
                  child: const AtribusiOsm(),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: IconButton.filled(
                      tooltip: 'Kembali',
                      style: IconButton.styleFrom(
                        fixedSize: const Size.square(AppSpace.touchTarget),
                        backgroundColor: p.surface,
                        foregroundColor: p.navy,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(AppIcons.arrowLeft),
                    ),
                  ),
                ),
                Positioned.fill(
                  top: tinggiPeta - 24,
                  child: Material(
                    color: p.surface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadius.xl),
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.pageMargin,
                        AppSpace.lg,
                        AppSpace.pageMargin,
                        AppSpace.lg,
                      ),
                      children: [
                        Text(_judul(lacak), style: text.headlineSmall),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          _keterangan(o),
                          style: text.bodyMedium?.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpace.md),
                        _Tahapan(status: o.status),
                        const SizedBox(height: AppSpace.md),
                        _KartuMitra(order: o),
                        const SizedBox(height: AppSpace.sm),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                o.judul,
                                style: text.bodyMedium?.copyWith(
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                            Text(
                              'Estimasi ${formatRupiah(o.estimatedPrice ?? 0)}',
                              style: text.titleSmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (lacak.galat != null) ...[
                          const SizedBox(height: AppSpace.sm),
                          ErrorBanner(pesan: lacak.galat!),
                        ],
                        if (o.status.bisaDibatalkan) ...[
                          const SizedBox(height: AppSpace.md),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.danger,
                              side: BorderSide(color: p.border),
                              minimumSize: const Size.fromHeight(
                                AppSpace.touchTarget,
                              ),
                            ),
                            onPressed: lacak.membatalkan
                                ? null
                                : () => _batalkan(lacak),
                            child: const Text('Batalkan Pesanan'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _judul(LacakProvider lacak) => switch (lacak.order.status) {
    OrderStatus.accepted => 'Montir bersiap berangkat',
    OrderStatus.onTheWay =>
      lacak.estimasiMenit == null
          ? 'Montir menuju lokasimu'
          : 'Montir tiba ±${formatMenit(lacak.estimasiMenit!)}',
    OrderStatus.inProgress => 'Montir sedang mengerjakan',
    _ => lacak.order.status.label,
  };

  String _keterangan(Order o) => switch (o.status) {
    OrderStatus.accepted =>
      'Posisi montir muncul di peta setelah ia berangkat.',
    OrderStatus.onTheWay =>
      'Estimasi dari jarak garis lurus × 1,3; waktu sebenarnya bisa berbeda.',
    OrderStatus.inProgress =>
      'Pesanan tidak bisa dibatalkan lagi. Kamu bayar setelah selesai.',
    _ => '',
  };
}

/// Empat tahap status Darurat (ALUR.md bagian 5): teks + ikon + warna.
class _Tahapan extends StatelessWidget {
  const _Tahapan({required this.status});

  final OrderStatus status;

  static const _urutan = [
    (OrderStatus.accepted, AppIcons.check),
    (OrderStatus.onTheWay, AppIcons.navigationArrow),
    (OrderStatus.inProgress, AppIcons.wrench),
    (OrderStatus.completed, AppIcons.flagCheckered),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final sekarang = _urutan.indexWhere((t) => t.$1 == status);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _urutan.length; i++)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= sekarang ? p.brand : p.surfaceSubtle,
                    border: Border.all(
                      color: i <= sekarang ? p.brand : p.border,
                    ),
                  ),
                  child: Icon(
                    _urutan[i].$2,
                    size: 18,
                    color: i <= sekarang ? Colors.white : p.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  _urutan[i].$1.label,
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(
                    color: i == sekarang ? p.navy : p.textSecondary,
                    fontWeight: i == sekarang ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _KartuMitra extends StatelessWidget {
  const _KartuMitra({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final r = order.relasi;
    final nama = r.namaMitra ?? 'Montir';
    final hp = r.hpMitra;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: p.navyTint,
            foregroundColor: p.navy,
            child: Text(
              nama.isEmpty ? '?' : nama[0].toUpperCase(),
              style: text.titleMedium?.copyWith(color: p.navy),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nama, style: text.titleMedium),
                Row(
                  children: [
                    Text(
                      r.tipeMitra?.label ?? 'Montir',
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                    if (r.ratingMitra != null && r.ratingMitra! > 0) ...[
                      const SizedBox(width: AppSpace.xs),
                      Icon(AppIconsFill.star, size: 16, color: p.brand),
                      const SizedBox(width: 2),
                      Text(
                        formatRating(r.ratingMitra!),
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (hp != null)
            IconButton.outlined(
              tooltip: 'Telepon montir',
              style: IconButton.styleFrom(
                fixedSize: const Size.square(AppSpace.touchTarget),
              ),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: hp)),
              icon: const Icon(AppIcons.phone),
            ),
        ],
      ),
    );
  }
}

class _Dibatalkan extends StatelessWidget {
  const _Dibatalkan({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            children: [
              const Spacer(),
              const IconTile(icon: AppIcons.xCircle, tone: IconTileTone.navy),
              const SizedBox(height: AppSpace.lg),
              Text('Pesanan dibatalkan', style: text.headlineSmall),
              const SizedBox(height: AppSpace.xs),
              Text(
                'Kamu tidak dikenai biaya. Butuh bantuan lagi? Tekan Darurat '
                'di Beranda.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const Spacer(),
              PrimaryButton(
                label: 'Kembali ke Beranda',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
