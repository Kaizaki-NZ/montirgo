import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/estimasi.dart';
import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/derek_provider.dart';
import '../../../providers/pesanan_aktif_provider.dart';
import '../../../services/catalog_service.dart';
import '../../../services/order_service.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/peta_osm.dart';
import '../../../widgets/pilih_jenis_kendaraan.dart';
import '../../../widgets/pilih_metode_bayar.dart';
import '../../../widgets/primary_button.dart';
import '../darurat/mencari_montir_screen.dart';
import '../garasi/pilih_kendaraan_garasi.dart';
import '../pilih_lokasi_screen.dart';

/// Layar 7 Pesan Derek: titik jemput, tujuan (wajib), kendaraan, dan estimasi
/// Rp150.000 + Rp15.000/km dari jemput ke tujuan.
class PesanDerekScreen extends StatelessWidget {
  const PesanDerekScreen({
    super.key,
    required this.lokasi,
    this.alamat,
    this.lama,
  });

  final LatLng lokasi;
  final String? alamat;

  /// Pesanan yang kendaraan (dan tujuannya, bila Derek) dipakai lagi.
  final Order? lama;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DerekProvider(
        katalog: context.read<CatalogService>(),
        kendaraan: context.read<VehicleService>(),
        jemput: lokasi,
        alamatJemput: alamat,
        lama: lama,
      )..muat(),
      child: const _Form(),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _peta = MapController();
  late final _kamera = PemaskanKamera(_peta, ambangMeter: 1);
  bool _mengirim = false;

  @override
  void dispose() {
    _peta.dispose();
    super.dispose();
  }

  Future<void> _ubahJemput() async {
    final form = context.read<DerekProvider>();
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(
        builder: (_) =>
            PilihLokasiScreen(awal: form.jemput, judul: 'Titik Jemput'),
      ),
    );
    if (hasil == null) return;
    form.ubahJemput(hasil.titik, alamat: hasil.alamat);
    if (form.tujuan == null) _peta.move(hasil.titik, 15);
  }

  Future<void> _ubahTujuan() async {
    final form = context.read<DerekProvider>();
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(
        builder: (_) => PilihLokasiScreen(
          awal: form.tujuan ?? form.jemput,
          harusDigeser: form.tujuan == null,
          judul: 'Tujuan Derek',
          labelTombol: 'Antar ke Sini',
        ),
      ),
    );
    if (hasil != null) form.ubahTujuan(hasil.titik, alamat: hasil.alamat);
  }

  Future<void> _pesan() async {
    final permintaan = context.read<DerekProvider>().permintaan();
    final userId = context.read<AuthProvider>().profile?.id;
    if (permintaan == null || userId == null) return;
    final metode = await tampilkanSheetBayar(
      context,
      ringkasan: permintaan.paket.name,
      estimasi: permintaan.estimasi.total,
      mitra: 'mitra derek',
      labelKirim: 'Pesan Derek',
      ikon: AppIcons.truck,
    );
    if (metode == null || !mounted) return;
    setState(() => _mengirim = true);
    try {
      final order = await context.read<OrderService>().buatDerek(
        permintaan,
        customerId: userId,
        metode: metode,
      );
      if (!mounted) return;
      context.read<PesananAktifProvider>().perbarui(order);
      // Ganti layar: kembali dari Mencari langsung ke Beranda.
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => MencariMontirScreen(order: order),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _mengirim = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(pesanError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<DerekProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Pesan Derek')),
      body: _isi(form),
      bottomNavigationBar: form.memuat || form.paket == null
          ? null
          : BarBawah(
              child: PrimaryButton(
                label: 'Pesan Derek Sekarang',
                icon: AppIcons.truck,
                loadingLabel: 'Mengirim…',
                isLoading: _mengirim,
                onPressed: form.estimasi == null || _mengirim ? null : _pesan,
              ),
            ),
    );
  }

  Widget _isi(DerekProvider form) {
    if (form.memuat) return const Center(child: CircularProgressIndicator());
    if (form.paket == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          ErrorBanner(
            pesan: form.galatMuat ?? 'Tarif derek belum tersedia. Coba lagi.',
          ),
          const SizedBox(height: AppSpace.md),
          OutlinedButton(onPressed: form.muat, child: const Text('Coba Lagi')),
        ],
      );
    }
    final tujuan = form.tujuan;
    _kamera.ikuti(form.jemput, tujuan, padding: const EdgeInsets.all(48));
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final estimasi = form.estimasi;
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      children: [
        SizedBox(
          height: 200,
          child: PetaOsm(
            controller: _peta,
            pusatAwal: form.jemput,
            zoomAwal: 15,
            garis: [form.jemput, ?tujuan],
            penanda: [
              penandaJemput(context, form.jemput),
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
              AppCard(
                child: Column(
                  children: [
                    _BarisTitik(
                      warna: p.success,
                      label: 'Titik Jemput',
                      isi: form.alamatJemput ?? 'Titik lokasimu di peta',
                      tombol: 'Ubah',
                      onTap: _ubahJemput,
                    ),
                    Divider(height: AppSpace.md, color: p.border),
                    _BarisTitik(
                      warna: p.primary,
                      label: 'Tujuan (Bengkel/Rumah)',
                      isi: tujuan == null
                          ? 'Belum dipilih'
                          : form.alamatTujuan ?? 'Titik tujuan di peta',
                      tombol: tujuan == null ? 'Pilih' : 'Ubah',
                      onTap: _ubahTujuan,
                    ),
                  ],
                ),
              ),
              if (form.lanjutanMontir) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  'Lokasi dan tujuan diisi dari saran montir. Kamu masih bisa '
                  'mengubahnya.',
                  style: text.bodySmall,
                ),
              ],
              if (form.tujuanTerlaluDekat) ...[
                const SizedBox(height: AppSpace.sm),
                const ErrorBanner(
                  pesan: 'Tujuan sama dengan titik jemput. Pilih tujuan yang lain.',
                ),
              ],
              const FieldLabel('Jenis Kendaraan'),
              PilihJenisKendaraan(
                dipilih: form.jenisKendaraan,
                onPilih: form.pilihJenis,
              ),
              PilihKendaraanGarasi(
                garasi: form.garasi,
                jenis: form.jenisKendaraan,
                dipilih: form.kendaraanDipilih,
                onPilih: form.pilihKendaraan,
                onDitambah: form.muat,
              ),
              const SizedBox(height: AppSpace.md),
              if (estimasi == null)
                Text(
                  'Pilih tujuan untuk melihat estimasi biaya.',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                )
              else
                _KartuEstimasi(estimasi: estimasi),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarisTitik extends StatelessWidget {
  const _BarisTitik({
    required this.warna,
    required this.label,
    required this.isi,
    required this.tombol,
    required this.onTap,
  });

  final Color warna;
  final String label;
  final String isi;
  final String tombol;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(AppIconsFill.circle, size: 12, color: warna),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.bodySmall),
              Text(
                isi,
                style: text.titleSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onTap,
          child: Text(tombol, semanticsLabel: '$tombol $label'),
        ),
      ],
    );
  }
}

class _KartuEstimasi extends StatelessWidget {
  const _KartuEstimasi({required this.estimasi});

  final EstimasiDerek estimasi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    const angka = [FontFeature.tabularFigures()];

    Widget baris(String label, String nilai, {bool total = false}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: total
                  ? text.titleSmall
                  : text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Text(
            nilai,
            style: (total ? text.titleLarge : text.bodyMedium)?.copyWith(
              color: total ? p.navy : p.textSecondary,
              fontFeatures: angka,
            ),
          ),
        ],
      ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          baris('Tarif dasar', formatRupiah(estimasi.tarifDasar)),
          baris(
            '±${formatJarak(estimasi.jarakKm)} × '
            '${formatRupiah(estimasi.tarifPerKm)}/km',
            formatRupiah(estimasi.biayaJarak),
          ),
          Divider(height: AppSpace.md, color: p.border),
          baris('Estimasi total', formatRupiah(estimasi.total), total: true),
          Text(
            'Jarak dihitung dari garis lurus × 1,3, bukan rute sebenarnya. '
            'Cara bayar dipilih setelah ini.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}
