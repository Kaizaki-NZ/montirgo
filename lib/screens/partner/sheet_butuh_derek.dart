import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/estimasi.dart';
import '../../core/format.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/vehicle.dart';
import '../../providers/order_aktif_mitra_provider.dart';
import '../../services/catalog_service.dart';
import '../../widgets/chip_pilihan.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/primary_button.dart';
import '../customer/pilih_lokasi_screen.dart';

const _alasanDerek = ['Mesin rusak berat', 'Butuh alat bengkel', 'Kecelakaan'];

/// Butuh Derek (layar 19): montir memilih alasan dan tujuan, lalu pelanggan
/// diminta menyetujui. Derek belum dipanggil sebelum pelanggan setuju.
Future<void> tampilkanSheetButuhDerek(
  BuildContext context,
  OrderAktifMitraProvider om,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => ChangeNotifierProvider.value(value: om, child: const _Isi()),
);

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  String? _alasan;
  LokasiTerpilih? _tujuan;
  Future<EstimasiDerek>? _estimasi;

  LatLng get _jemput =>
      context.read<OrderAktifMitraProvider>().order.titikJemput;

  /// Tujuan hampir sama dengan lokasi kendaraan: peta belum digeser.
  bool get _terlaluDekat {
    final t = _tujuan?.titik;
    return t != null &&
        haversineKm(
              _jemput.latitude,
              _jemput.longitude,
              t.latitude,
              t.longitude,
            ) <
            kJarakMinDerekKm;
  }

  Future<void> _pilihTujuan() async {
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(
        builder: (_) => PilihLokasiScreen(
          awal: _tujuan?.titik ?? _jemput,
          harusDigeser: _tujuan == null,
          judul: 'Tujuan Derek',
          labelTombol: 'Antar ke Sini',
        ),
      ),
    );
    if (hasil == null || !mounted) return;
    final order = context.read<OrderAktifMitraProvider>().order;
    setState(() {
      _tujuan = hasil;
      _estimasi = context.read<CatalogService>().estimasiDerek(
        order.jenisKendaraan ?? VehicleType.motor,
        _jemput,
        hasil.titik,
      );
    });
  }

  Future<void> _kirim(OrderAktifMitraProvider om) async {
    final berhasil = await om.sarankanDerek(
      alasan: _alasan!,
      tujuan: _tujuan!.titik,
      alamatTujuan: _tujuan!.alamat,
    );
    if (berhasil && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final om = context.watch<OrderAktifMitraProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final tujuan = _tujuan;
    final biayaCek = om.order.biayaCek;
    final siap = _alasan != null && tujuan != null && !_terlaluDekat;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.pageMargin,
        0,
        AppSpace.pageMargin,
        AppSpace.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(
                icon: AppIcons.warning,
                size: 48,
                tone: IconTileTone.danger,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kendaraan tidak bisa diperbaiki di lokasi',
                      style: text.titleLarge,
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      'Sarankan derek. Pelanggan melihat biayanya dulu, lalu '
                      'setuju atau menolak.',
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const FieldLabel('Alasan'),
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              for (final a in _alasanDerek)
                ChipPilihan(
                  label: a,
                  dipilih: _alasan == a,
                  onTap: () => setState(() => _alasan = a),
                ),
            ],
          ),
          const FieldLabel('Tujuan Derek'),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
              alignment: Alignment.centerLeft,
            ),
            onPressed: _pilihTujuan,
            icon: const Icon(AppIcons.mapPin),
            label: Text(
              tujuan == null
                  ? 'Pilih bengkel tujuan di peta'
                  : tujuan.alamat ?? 'Titik tujuan di peta',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_terlaluDekat) ...[
            const SizedBox(height: AppSpace.xs),
            const ErrorBanner(
              pesan: 'Tujuan sama dengan lokasi kendaraan. Geser petanya.',
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              children: [
                if (_estimasi != null && !_terlaluDekat)
                  FutureBuilder<EstimasiDerek>(
                    future: _estimasi,
                    builder: (context, snap) => _Baris(
                      label: 'Estimasi derek',
                      nilai: snap.hasData
                          ? formatRupiah(snap.data!.total)
                          : snap.hasError
                          ? 'Belum bisa dihitung'
                          : 'Menghitung…',
                    ),
                  ),
                _Baris(
                  label: 'Biaya cek untukmu',
                  nilai: formatRupiah(biayaCek),
                ),
                _Baris(
                  label: 'Pendapatanmu (90%)',
                  nilai: formatRupiah(pendapatanBersih(biayaCek)),
                  tebal: true,
                ),
              ],
            ),
          ),
          if (om.galat != null) ...[
            const SizedBox(height: AppSpace.sm),
            ErrorBanner(pesan: om.galat!),
          ],
          const SizedBox(height: AppSpace.md),
          PrimaryButton(
            label: 'Sarankan ke Pelanggan',
            icon: AppIcons.truck,
            isLoading: om.memproses,
            loadingLabel: 'Mengirim…',
            onPressed: siap ? () => _kirim(om) : null,
          ),
          const SizedBox(height: AppSpace.xs),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris({required this.label, required this.nilai, this.tebal = false});

  final String label;
  final String nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final gaya = tebal
        ? text.titleSmall
        : text.bodyMedium?.copyWith(color: p.textSecondary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: gaya)),
          const SizedBox(width: AppSpace.sm),
          Text(
            nilai,
            style: gaya?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
