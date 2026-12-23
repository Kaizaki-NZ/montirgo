import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/pendapatan.dart';
import '../../providers/auth_provider.dart';
import '../../providers/koneksi_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/chip_layanan.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';

const _namaHari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _angkaTabular = [FontFeature.tabularFigures()];

/// Layar 10 Pendapatan (Stitch 10): total minggu ini & hari ini, grafik
/// harian, dan riwayat order selesai. Semua nominal sudah bersih (90%).
class PendapatanScreen extends StatefulWidget {
  const PendapatanScreen({super.key});

  @override
  State<PendapatanScreen> createState() => _PendapatanScreenState();
}

class _PendapatanScreenState extends State<PendapatanScreen> with SaatPulih {
  late Future<RingkasanPendapatan> _ringkasan;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  void _muat() {
    final id = context.read<AuthProvider>().profile!.id;
    _ringkasan = context
        .read<OrderService>()
        .daftarMitra(id)
        .then((daftar) => RingkasanPendapatan.dari(daftar, clock.now()));
  }

  @override
  void saatPulih() => _segarkan();

  Future<void> _segarkan() async {
    setState(_muat);
    try {
      await _ringkasan;
    } catch (_) {
      // Galat ditampilkan FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Header navy: ikon status bar harus terang.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: FutureBuilder<RingkasanPendapatan>(
          future: _ringkasan,
          builder: (context, snap) {
            final selesaiMemuat = snap.connectionState == ConnectionState.done;
            final data = selesaiMemuat ? snap.data : null;
            return Column(
              children: [
                _Header(data: data),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _segarkan,
                    child: !selesaiMemuat
                        ? const Center(child: CircularProgressIndicator())
                        : data == null
                        ? const _Galat()
                        : _Isi(data: data),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Header navy dengan kartu total. Navy dipakai di mode terang dan gelap,
/// jadi teksnya selalu putih.
class _Header extends StatelessWidget {
  const _Header({required this.data});

  final RingkasanPendapatan? data;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final d = data;
    final putihRedup = Colors.white.withValues(alpha: 0.8);
    final kecil = text.bodySmall?.copyWith(
      color: putihRedup,
      fontFeatures: _angkaTabular,
    );
    final perubahan = d?.perubahanPersen;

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
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pendapatan',
                      style: text.headlineSmall?.copyWith(color: Colors.white),
                    ),
                  ),
                  if (d != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: AppSpace.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        formatRentangTanggal(d.senin, d.minggu),
                        style: text.labelSmall?.copyWith(color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpace.xs,
                      runSpacing: AppSpace.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Total Minggu Ini', style: kecil),
                        if (perubahan != null)
                          StatusChip(
                            label:
                                '${perubahan >= 0 ? '+' : '−'}'
                                '${perubahan.abs()}% dari minggu lalu',
                            tone: perubahan >= 0
                                ? ChipTone.success
                                : ChipTone.danger,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      d == null ? '…' : formatRupiah(d.mingguIni),
                      style: text.displaySmall?.copyWith(
                        color: Colors.white,
                        fontFeatures: _angkaTabular,
                      ),
                    ),
                    Text('Bersih setelah potongan aplikasi 10%', style: kecil),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      d == null
                          ? 'Hari ini …'
                          : 'Hari ini ${formatRupiah(d.hariIni)} • '
                                '${d.orderHariIni} order',
                      style: text.titleSmall?.copyWith(
                        color: Colors.white,
                        fontFeatures: _angkaTabular,
                      ),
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

class _Galat extends StatelessWidget {
  const _Galat();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.pageMargin),
      children: const [
        ErrorBanner(
          pesan:
              'Pendapatan belum bisa dimuat. Tarik ke bawah untuk mencoba '
              'lagi.',
        ),
      ],
    );
  }
}

class _Isi extends StatelessWidget {
  const _Isi({required this.data});

  final RingkasanPendapatan data;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final selesai = data.selesai;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        AppSpace.md,
        AppSpace.pageMargin,
        AppSpace.lg,
      ),
      children: [
        _KartuGrafik(data: data),
        const SizedBox(height: AppSpace.lg),
        if (selesai.isEmpty)
          const SegeraHadir(
            icon: AppIcons.wallet,
            judul: 'Belum ada order selesai',
            isi: 'Pendapatan dari order yang kamu selesaikan muncul di sini.',
          )
        else ...[
          Text('Riwayat Order Selesai', style: text.titleMedium),
          Text(
            'Nominal yang tampil sudah bersih (90% dari harga order).',
            style: text.bodySmall,
          ),
          const SizedBox(height: AppSpace.sm),
          for (final o in selesai) ...[
            _KartuOrder(order: o),
            const SizedBox(height: AppSpace.sm),
          ],
        ],
      ],
    );
  }
}

/// Grafik batang Senin–Minggu: hari ini oranye, hari lain tint navy.
class _KartuGrafik extends StatelessWidget {
  const _KartuGrafik({required this.data});

  final RingkasanPendapatan data;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final tertinggi = data.harian.reduce((a, b) => a > b ? a : b);
    final uraian = [
      for (var i = 0; i < 7; i++)
        '${_namaHari[i]} ${formatRupiah(data.harian[i])}',
    ].join(', ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Pendapatan Harian', style: text.titleMedium),
              ),
              Text('Dalam ribuan (Rp)', style: text.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Semantics(
            label: 'Grafik pendapatan harian: $uraian',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 148,
                child: BarChart(
                  BarChartData(
                    minY: 0,
                    // Ruang di atas batang tertinggi untuk label angkanya.
                    maxY: tertinggi == 0 ? 1 : tertinggi * 1.25,
                    alignment: BarChartAlignment.spaceAround,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(
                      show: true,
                      border: Border(bottom: BorderSide(color: p.border)),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      leftTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 26,
                          getTitlesWidget: (nilai, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(
                              _namaHari[nilai.toInt()],
                              style: text.labelSmall?.copyWith(
                                color: nilai.toInt() == data.indeksHariIni
                                    ? p.primary
                                    : p.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipColor: (_) => AppPalette.light.navy,
                        getTooltipItem: (grup, _, _, _) => BarTooltipItem(
                          '${_namaHari[grup.x]}\n'
                          '${formatRupiah(data.harian[grup.x])}',
                          text.labelSmall!.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < 7; i++)
                        BarChartGroupData(x: i, barRods: [_batang(i, p, text)]),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (tertinggi == 0) ...[
            const SizedBox(height: AppSpace.xs),
            Text('Belum ada pendapatan minggu ini.', style: text.bodySmall),
          ],
        ],
      ),
    );
  }

  BarChartRodData _batang(int i, AppPalette p, TextTheme text) {
    final hariIni = i == data.indeksHariIni;
    final nilai = data.harian[i];
    return BarChartRodData(
      toY: nilai.toDouble(),
      width: 28,
      color: hariIni ? p.brand : p.navyTint,
      // Tint navy nyaris sama dengan putihnya kartu; garis tepi memperjelas.
      borderSide: hariIni || nilai == 0
          ? BorderSide.none
          : BorderSide(color: p.navy.withValues(alpha: 0.25)),
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.sm),
      ),
      label: BarChartRodLabel(
        show: nilai > 0,
        text: formatDalamRibuan(nilai),
        style: text.labelSmall?.copyWith(
          color: hariIni ? p.textPrimary : p.textSecondary,
          fontFeatures: _angkaTabular,
        ),
      ),
    );
  }
}

class _KartuOrder extends StatelessWidget {
  const _KartuOrder({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = order;
    final kendaraan = o.namaKendaraan ?? o.jenisKendaraan?.label;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpace.xs,
                  runSpacing: AppSpace.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChipLayanan(o.serviceType),
                    Text(
                      formatTanggalJamSingkat(
                        RingkasanPendapatan.waktuSelesai(o),
                      ),
                      style: text.bodySmall?.copyWith(
                        fontFeatures: _angkaTabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  [o.judul, ?kendaraan].join(' • '),
                  style: text.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (o.paymentMethod != null)
                  Text(
                    o.kekurangan > 0
                        ? 'Digital • menunggu pelunasan pelanggan'
                        : o.paymentMethod == PaymentMethod.digital
                        ? 'Digital • masuk ke pendapatan'
                        : 'Tunai • diterima langsung',
                    style: text.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Text(
            '+${formatRupiah(o.partnerEarning ?? 0)}',
            style: text.titleMedium?.copyWith(
              color: o.kekurangan > 0 ? p.textSecondary : p.success,
              fontFeatures: _angkaTabular,
            ),
          ),
        ],
      ),
    );
  }
}
