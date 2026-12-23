import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../models/alamat_tersimpan.dart';
import '../../providers/data_pribadi_provider.dart';
import '../../providers/lokasi_provider.dart';
import '../../widgets/peta_osm.dart';
import '../../widgets/primary_button.dart';
import 'alamat_tersimpan_screen.dart' show ikonAlamat;

/// Hasil layar Pilih Lokasi di Peta.
class LokasiTerpilih {
  const LokasiTerpilih(this.titik, this.alamat);

  final LatLng titik;
  final String? alamat;
}

/// Pilih lokasi manual: pengguna menggeser peta sampai pin di tengah tepat di
/// lokasinya. Dipakai saat GPS gagal / izin ditolak, atau untuk mengubah lokasi.
class PilihLokasiScreen extends StatefulWidget {
  const PilihLokasiScreen({
    super.key,
    this.awal,
    this.judul = 'Pilih Lokasi di Peta',
    this.labelTombol = 'Pakai Lokasi Ini',
    this.harusDigeser = false,
    this.denganTersimpan = true,
  });

  /// Titik awal; null = tampilan seluruh Indonesia.
  final LatLng? awal;
  final String judul;
  final String labelTombol;

  /// True bila [awal] hanya titik pandang, bukan pilihan yang masuk akal
  /// (mis. tujuan derek dibuka di titik jemput).
  final bool harusDigeser;

  /// Tampilkan alamat tersimpan pelanggan sebagai pilihan cepat.
  final bool denganTersimpan;

  @override
  State<PilihLokasiScreen> createState() => _PilihLokasiScreenState();
}

class _PilihLokasiScreenState extends State<PilihLokasiScreen> {
  final _peta = MapController();
  late LatLng _tengah = widget.awal ?? kTengahIndonesia;
  late bool _sudahDigeser = widget.awal != null && !widget.harusDigeser;
  String? _alamat;
  bool _memuatAlamat = false;
  Timer? _jeda;
  int _nomor = 0;

  @override
  void initState() {
    super.initState();
    if (_sudahDigeser) _cariAlamat();
    if (widget.denganTersimpan) {
      // Microtask: bisa memberi tahu pendengar, dan ini di tengah build.
      Future.microtask(context.read<AlamatProvider>().muatBilaPerlu);
    }
  }

  @override
  void dispose() {
    _jeda?.cancel();
    _peta.dispose();
    super.dispose();
  }

  void _petaBergerak(MapCamera kamera, bool olehPengguna) {
    _tengah = kamera.center;
    if (!olehPengguna) return;
    _sudahDigeser = true;
    // Cari alamat setelah peta berhenti digeser, bukan di setiap gerakan.
    _jeda?.cancel();
    _jeda = Timer(const Duration(milliseconds: 600), _cariAlamat);
    if (!_memuatAlamat) setState(() => _memuatAlamat = true);
  }

  Future<void> _cariAlamat() async {
    final nomor = ++_nomor;
    setState(() => _memuatAlamat = true);
    final alamat = await context.read<LokasiProvider>().layanan.alamatDari(
      _tengah,
    );
    if (!mounted || nomor != _nomor) return;
    setState(() {
      _alamat = alamat;
      _memuatAlamat = false;
    });
  }

  /// Alamat yang disimpan dipakai apa adanya, termasuk patokannya.
  void _pakaiTersimpan(AlamatTersimpan a) {
    _jeda?.cancel();
    _nomor++; // abaikan pencarian alamat yang masih berjalan
    _peta.move(a.titik, 17);
    setState(() {
      _tengah = a.titik;
      _sudahDigeser = true;
      _alamat = a.alamat ?? a.label;
      _memuatAlamat = false;
    });
  }

  Future<void> _keLokasiku() async {
    try {
      final titik = await context
          .read<LokasiProvider>()
          .layanan
          .posisiSaatIni();
      if (!mounted) return;
      _peta.move(titik, 17);
      _tengah = titik;
      _sudahDigeser = true;
      _cariAlamat();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lokasi GPS belum ditemukan. Geser peta ke lokasimu secara manual.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final perluDekat = !_sudahDigeser;
    final tersimpan = widget.denganTersimpan
        ? context.watch<AlamatProvider>().daftar ?? const <AlamatTersimpan>[]
        : const <AlamatTersimpan>[];

    return Scaffold(
      appBar: AppBar(title: Text(widget.judul)),
      body: Stack(
        children: [
          PetaOsm(
            controller: _peta,
            pusatAwal: _tengah,
            zoomAwal: widget.awal == null
                ? 4.5
                : widget.harusDigeser
                ? 14
                : 17,
            onPosisiBerubah: _petaBergerak,
          ),
          // Pin di tengah peta; ujung bawah pin menunjuk titik yang dipilih.
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 40),
                child: Icon(AppIconsFill.mapPin, size: 44, color: p.brand),
              ),
            ),
          ),
          Positioned(
            right: AppSpace.pageMargin,
            top: AppSpace.pageMargin,
            child: FloatingActionButton.small(
              heroTag: 'lokasiku-pilih',
              tooltip: 'Ke lokasiku',
              onPressed: _keLokasiku,
              child: const Icon(AppIcons.crosshair),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.md,
            AppSpace.pageMargin,
            AppSpace.pageMargin,
          ),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (tersimpan.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: AppSpace.xs,
                    children: [
                      for (final a in tersimpan)
                        ActionChip(
                          avatar: Icon(
                            ikonAlamat(a.label),
                            size: 18,
                            color: p.navy,
                          ),
                          label: Text(a.label),
                          tooltip: 'Pakai alamat ${a.label}',
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          onPressed: () => _pakaiTersimpan(a),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
              Row(
                children: [
                  Icon(AppIcons.mapPin, color: p.brand),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Text(
                      perluDekat
                          ? widget.harusDigeser
                                ? 'Geser peta sampai pin tepat di tujuan.'
                                : 'Geser dan perbesar peta sampai pin tepat di lokasimu.'
                          : _memuatAlamat
                          ? 'Mencari alamat…'
                          : _alamat ?? 'Alamat tidak ditemukan, titik di peta tetap dipakai.',
                      style: text.bodyMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              PrimaryButton(
                label: widget.labelTombol,
                onPressed: perluDekat
                    ? null
                    : () =>
                          Navigator.of(context)
                              .pop(LokasiTerpilih(_tengah, _alamat)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
