import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/estimasi.dart';
import '../../../core/format.dart';
import '../../../core/teks_bayar.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../models/vehicle.dart';
import '../../../providers/lacak_provider.dart';
import '../../../services/catalog_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/peta_osm.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/status_chip.dart';

/// Konfirmasi Derek (layar 28): montir menyarankan derek; pelanggan melihat
/// biaya cek + estimasi derek dulu, lalu setuju atau menolak. Ditampilkan oleh
/// layar Lacak selama sarannya belum dijawab.
class KonfirmasiDerekScreen extends StatefulWidget {
  const KonfirmasiDerekScreen({
    super.key,
    required this.lacak,
    required this.onSetuju,
    required this.onTolak,
  });

  final LacakProvider lacak;
  final VoidCallback onSetuju;
  final VoidCallback onTolak;

  @override
  State<KonfirmasiDerekScreen> createState() => _KonfirmasiDerekScreenState();
}

class _KonfirmasiDerekScreenState extends State<KonfirmasiDerekScreen> {
  final _peta = MapController();
  late final _kamera = PemaskanKamera(_peta, ambangMeter: 1);
  late Future<EstimasiDerek?> _estimasi = _hitung();

  Order get _order => widget.lacak.order;

  Future<EstimasiDerek?> _hitung() async {
    final tujuan = _order.saranDerek?.tujuan;
    if (tujuan == null) return null;
    return context.read<CatalogService>().estimasiDerek(
      _order.jenisKendaraan ?? VehicleType.motor,
      _order.titikJemput,
      tujuan,
    );
  }

  @override
  void dispose() {
    _peta.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final saran = o.saranDerek!;
    final tujuan = saran.tujuan;
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final proses = widget.lacak.memproses;
    _kamera.ikuti(o.titikJemput, tujuan, padding: const EdgeInsets.all(48));

    return FutureBuilder<EstimasiDerek?>(
      future: _estimasi,
      builder: (context, snap) {
        final estimasi = snap.data;
        final galatMuat = snap.hasError;
        return Scaffold(
          appBar: AppBar(title: const Text('Saran Derek')),
          body: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.lg),
            children: [
              SizedBox(
                height: 200,
                child: PetaOsm(
                  controller: _peta,
                  pusatAwal: o.titikJemput,
                  zoomAwal: 15,
                  garis: [o.titikJemput, ?tujuan],
                  penanda: [
                    penandaJemput(context, o.titikJemput),
                    if (tujuan != null) penandaAntar(context, tujuan),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.pageMargin,
                  AppSpace.md,
                  AppSpace.pageMargin,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const IconTile(icon: AppIcons.truck, size: 48),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Montir menyarankan derek',
                                style: text.titleLarge,
                              ),
                              const SizedBox(height: AppSpace.xxs),
                              Text(
                                '${o.relasi.namaMitra ?? 'Montir'} menilai '
                                'kendaraanmu perlu dibawa ke bengkel.',
                                style: text.bodyMedium?.copyWith(
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppCard(
                      child: Column(
                        children: [
                          _Baris(
                            label: 'Alasan',
                            nilai: StatusChip(
                              label: saran.alasan,
                              tone: ChipTone.danger,
                            ),
                          ),
                          _Baris(
                            label: 'Tujuan',
                            nilai: _teks(
                              context,
                              '${saran.alamatTujuan ?? 'Titik di peta'}'
                              '${estimasi == null ? '' : ' • ${formatJarak(estimasi.jarakKm)}'}',
                            ),
                          ),
                          Divider(height: AppSpace.md, color: p.border),
                          _Baris(
                            label: 'Biaya cek montir (sudah dikerjakan)',
                            nilai: _teks(context, formatRupiah(o.biayaCek)),
                          ),
                          _Baris(
                            label: 'Estimasi biaya derek',
                            nilai: _teks(
                              context,
                              estimasi != null
                                  ? formatRupiah(estimasi.total)
                                  : snap.connectionState == ConnectionState.done
                                  ? 'Belum ada'
                                  : 'Menghitung…',
                            ),
                          ),
                          if (estimasi != null) ...[
                            Divider(height: AppSpace.md, color: p.border),
                            _Baris(
                              label: 'Total estimasi',
                              tebal: true,
                              nilai: _teks(
                                context,
                                formatRupiah(o.biayaCek + estimasi.total),
                                tebal: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (galatMuat) ...[
                      const SizedBox(height: AppSpace.sm),
                      const ErrorBanner(
                        pesan: 'Estimasi biaya derek belum bisa dimuat.',
                      ),
                      TextButton(
                        onPressed: () => setState(() => _estimasi = _hitung()),
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                    const SizedBox(height: AppSpace.sm),
                    Container(
                      padding: const EdgeInsets.all(AppSpace.sm),
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(AppIcons.info, size: 18, color: p.textSecondary),
                          const SizedBox(width: AppSpace.xs),
                          Expanded(
                            child: Text(
                              'Kalau setuju: ${o.kalimatBiayaCek} Biaya derek '
                              'dibayar terpisah di pesanan berikutnya.\n'
                              'Kalau menolak: montir melanjutkan di tempat dan '
                              'biaya cek tetap dibayar, termasuk di harga '
                              'final.',
                              style: text.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.lacak.galat != null) ...[
                      const SizedBox(height: AppSpace.sm),
                      ErrorBanner(pesan: widget.lacak.galat!),
                    ],
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: BarBawah(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(
                  label: 'Setuju, Pesan Derek',
                  icon: AppIcons.truck,
                  isLoading: proses,
                  loadingLabel: 'Mengirim…',
                  onPressed: estimasi == null || proses
                      ? null
                      : widget.onSetuju,
                ),
                const SizedBox(height: AppSpace.xs),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSpace.touchTarget),
                  ),
                  onPressed: proses ? null : widget.onTolak,
                  child: const Text(
                    'Tolak, Lanjut Diperbaiki di Tempat',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _teks(BuildContext context, String isi, {bool tebal = false}) {
    final text = Theme.of(context).textTheme;
    return Text(
      isi,
      textAlign: TextAlign.right,
      style: (tebal ? text.titleMedium : text.titleSmall)?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris({required this.label, required this.nilai, this.tebal = false});

  final String label;
  final Widget nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: tebal
                  ? text.titleSmall
                  : text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Align(alignment: Alignment.topRight, child: nilai),
          ),
        ],
      ),
    );
  }
}
