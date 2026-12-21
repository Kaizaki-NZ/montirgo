import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/colors.dart';

/// Titik tengah Indonesia, dipakai hanya untuk tampilan awal peta saat lokasi
/// pengguna belum diketahui (bukan lokasi bawaan pesanan).
const LatLng kTengahIndonesia = LatLng(-2.5, 118);

/// Peta OpenStreetMap dengan atribusi wajib (lisensi ODbL & kebijakan tile
/// OSM) dan tile gelap saat mode gelap (MASTER.md bagian 9).
class PetaOsm extends StatelessWidget {
  const PetaOsm({
    super.key,
    required this.controller,
    required this.pusatAwal,
    this.zoomAwal = 16,
    this.penanda = const [],
    this.onPosisiBerubah,
    this.posisiAtribusi = Alignment.bottomRight,
    this.tampilkanAtribusi = true,
  });

  /// False di tes widget supaya tidak mengunduh tile dari internet.
  static bool tileAktif = true;

  final MapController controller;
  final LatLng pusatAwal;
  final double zoomAwal;
  final List<Marker> penanda;
  final PositionCallback? onPosisiBerubah;

  /// Letak teks atribusi OSM; pindahkan bila bagian bawah peta tertutup sheet.
  final Alignment posisiAtribusi;

  /// False bila layar memasang [AtribusiOsm] sendiri di tempat yang tidak
  /// tertutup kartu atau sheet. Atribusi tetap wajib terlihat.
  final bool tampilkanAtribusi;

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: pusatAwal,
        initialZoom: zoomAwal,
        minZoom: 4,
        maxZoom: 19,
        backgroundColor: AppPalette.of(context).surfaceSubtle,
        // Peta tidak ikut berputar; cukup geser dan cubit (pinch) untuk zoom.
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onPositionChanged: onPosisiBerubah,
      ),
      children: [
        if (tileAktif)
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'id.montirgo.montirgo',
            tileBuilder: gelap ? darkModeTileBuilder : null,
          ),
        MarkerLayer(markers: penanda),
        // Atribusi wajib selalu terlihat (lisensi ODbL & kebijakan tile OSM).
        if (tampilkanAtribusi)
          SafeArea(
            child: SimpleAttributionLayer.singleLink(
              text: '© OpenStreetMap contributors',
              alignment: posisiAtribusi,
              onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
              ),
            ),
          ),
      ],
    );
  }
}

/// Teks atribusi OSM untuk dipasang di luar peta (mis. di bawah kartu
/// sapaan Beranda). Ketuk untuk membuka halaman hak cipta OSM.
class AtribusiOsm extends StatelessWidget {
  const AtribusiOsm({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      link: true,
      child: GestureDetector(
        onTap: () =>
            launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: p.surface.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '© OpenStreetMap contributors',
            style: TextStyle(fontSize: 11, color: p.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// Penanda posisi pengguna: titik biru dengan lingkar putih.
Marker penandaSaya(BuildContext context, LatLng titik) {
  final p = AppPalette.of(context);
  return Marker(
    point: titik,
    width: 28,
    height: 28,
    child: Container(
      decoration: BoxDecoration(
        color: p.mapBlue,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
      ),
    ),
  );
}
