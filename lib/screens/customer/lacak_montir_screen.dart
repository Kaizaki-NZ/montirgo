import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/teks_bayar.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/service_package.dart';
import '../../providers/koneksi_provider.dart';
import '../../providers/lacak_provider.dart';
import '../../providers/pesanan_aktif_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/dialog_batal.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/kartu_ajuan_harga.dart';
import '../../widgets/kartu_lanjut_derek.dart';
import '../../widgets/kartu_mitra.dart';
import '../../widgets/peta_osm.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/tahapan_status.dart';
import 'bayar_ulasan_screen.dart';
import 'darurat/mencari_montir_screen.dart';
import 'derek/konfirmasi_derek_screen.dart';
import 'derek/pesan_derek_screen.dart';
import 'servis/pilih_cara_servis_screen.dart';
import 'sheet_keamanan.dart';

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
        context.read<PesananAktifProvider>().pemberitahu,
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

class _IsiState extends State<_Isi> with SaatPulih {
  @override
  void saatPulih() => context.read<LacakProvider>().muatUlang();

  final _peta = MapController();
  late final _kamera = PemaskanKamera(_peta);
  bool _pindah = false;

  /// Pindah layar sesuai status: selesai → bayar, dicarikan ulang → Mencari.
  /// Bila chat atau dialog sedang terbuka di atasnya, menunggu ditutup dulu
  /// (layar ini dibangun ulang begitu kembali di depan).
  void _ikutiStatus(Order o) {
    final diDepan = ModalRoute.of(context)?.isCurrent ?? true;
    if (_pindah || !diDepan) return;
    final Widget? tujuan = switch (o.status) {
      // Servis Berkala tidak pernah kembali mencari; ini hanya Darurat/Derek.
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

  /// Setuju diderek: langsung ke form Pesan Derek dengan tujuan saran montir.
  /// Montir menutup ordernya sendiri setelah memfoto kendaraan.
  Future<void> _setujuDerek(LacakProvider lacak) async {
    final berhasil = await lacak.jawabDerek(setuju: true);
    if (!berhasil || !mounted || _pindah) return;
    _pindah = true;
    final o = lacak.order;
    context.read<PesananAktifProvider>().perbarui(o);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PesanDerekScreen(
          lokasi: o.titikJemput,
          alamat: o.pickupAddress,
          lama: o,
        ),
      ),
    );
  }

  Future<void> _batalkan(LacakProvider lacak) async {
    final alasan = await tampilkanDialogBatal(
      context,
      isi:
          '${lacak.order.sebutanMitra} yang sudah menerima pesananmu akan '
          'diberi tahu. ${lacak.order.kalimatBatal} Pilih alasannya:',
      daftarAlasan: alasanBatalDitangani(lacak.order.sebutanMitra),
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
    if (o.menungguJawabanDerek) {
      return KonfirmasiDerekScreen(
        lacak: lacak,
        onSetuju: () => _setujuDerek(lacak),
        onTolak: () => lacak.jawabDerek(setuju: false),
      );
    }

    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final dituju = o.titikDituju;
    final tujuan = o.titikTujuan;
    final mitra = lacak.posisiMitra;
    _kamera.ikuti(dituju, mitra);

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
                    pusatAwal: dituju,
                    zoomAwal: 15,
                    tampilkanAtribusi: false,
                    penanda: [
                      if (tujuan == null)
                        penandaTujuan(context, o.titikJemput)
                      else ...[
                        penandaJemput(context, o.titikJemput),
                        penandaAntar(context, tujuan),
                      ],
                      if (mitra != null)
                        penandaMitra(
                          context,
                          mitra,
                          ikon: o.derek ? AppIconsFill.truck : null,
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: tinggiPeta - 52,
                  right: AppSpace.sm,
                  child: const AtribusiOsm(),
                ),
                Positioned(
                  top: tinggiPeta - 116, // di atas teks atribusi peta
                  right: AppSpace.pageMargin,
                  child: TombolSos(order: o),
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
                        if (o.menungguJawabanHarga) ...[
                          const SizedBox(height: AppSpace.md),
                          KartuAjuanHarga(lacak: lacak),
                        ],
                        const SizedBox(height: AppSpace.md),
                        TahapanStatus(order: o),
                        const SizedBox(height: AppSpace.md),
                        KartuMitraPesanan(order: o),
                        const SizedBox(height: AppSpace.sm),
                        // Wrap: harga turun ke baris baru saat teks HP besar.
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: AppSpace.sm,
                          children: [
                            Text(
                              o.judul,
                              style: text.bodyMedium?.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                            Text(
                              '${o.derekDisetujui ? 'Biaya cek ${formatRupiah(o.biayaCek)}' : 'Estimasi ${formatRupiah(o.estimatedPrice ?? 0)}'}'
                              '${o.paymentMethod == null ? '' : ' • ${o.paymentMethod!.label}'}',
                              style: text.titleSmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (tujuan != null) ...[
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            'Diantar ke: '
                            '${o.dropoffAddress ?? 'titik tujuan di peta'}',
                            style: text.bodyMedium?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                        if (o.derekDisetujui) ...[
                          const SizedBox(height: AppSpace.md),
                          KartuLanjutDerek(order: o, gantiLayar: true),
                        ],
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
                            onPressed: lacak.memproses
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
    OrderStatus.accepted => '${lacak.order.sebutanMitra} bersiap berangkat',
    OrderStatus.onTheWay =>
      lacak.estimasiMenit == null
          ? '${lacak.order.sebutanMitra} menuju lokasimu'
          : '${lacak.order.sebutanMitra} tiba ±${formatMenit(lacak.estimasiMenit!)}',
    OrderStatus.inProgress when lacak.order.menungguJawabanHarga =>
      '${lacak.order.sebutanMitra} mengajukan harga baru',
    OrderStatus.inProgress when lacak.order.derek =>
      'Kendaraanmu sedang diantar',
    OrderStatus.inProgress when lacak.order.derekDisetujui =>
      'Kamu setuju diderek',
    OrderStatus.inProgress => 'Montir sedang mengerjakan',
    _ => lacak.order.labelStatus,
  };

  String _keterangan(Order o) => switch (o.status) {
    OrderStatus.accepted =>
      'Posisi ${o.sebutanMitra.toLowerCase()} muncul di peta setelah ia berangkat.',
    OrderStatus.onTheWay =>
      'Estimasi dari jarak garis lurus × 1,3; waktu sebenarnya bisa berbeda.',
    OrderStatus.inProgress when o.menungguJawabanHarga =>
      'Pekerjaan baru bisa ditutup setelah kamu menjawab.',
    OrderStatus.inProgress
        when o.ajuanHarga?.jawaban == JawabanHarga.disetujui &&
            !o.derekDisetujui =>
      'Kamu menyetujui harga sampai ${formatRupiah(o.batasHarga)}. '
          '${o.kalimatBayarBerjalan}',
    OrderStatus.inProgress when o.derekDisetujui =>
      'Montir memfoto kondisi kendaraan, lalu menutup pengecekannya. '
          '${o.kalimatBiayaCek}',
    OrderStatus.inProgress when o.derekDitolak =>
      'Kamu memilih tanpa derek. Montir melanjutkan di tempat. '
          '${o.kalimatBayarBerjalan}',
    OrderStatus.inProgress =>
      'Pesanan tidak bisa dibatalkan lagi. ${o.kalimatBayarBerjalan}',
    _ => '',
  };
}

class _Dibatalkan extends StatelessWidget {
  const _Dibatalkan({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final servis = order.serviceType == ServiceType.routine;
    final olehMitra = order.cancelReason == CancelReason.partnerDeclined;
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
                servis
                    ? '${olehMitra ? 'Mitra membatalkan: ${order.cancelNote ?? '-'}. ' : ''}'
                          '${order.kalimatBatal}'
                    : '${order.kalimatBatal} Butuh bantuan lagi? Tekan '
                          '${order.serviceType.label} di Beranda.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const Spacer(),
              if (servis && olehMitra) ...[
                PrimaryButton(
                  label: 'Pilih Mitra Lain',
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => UlangiServisScreen(lama: order),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Kembali ke Beranda'),
                ),
              ] else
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
