import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_icons.dart';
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
    this.garis = const [],
    this.onPosisiBerubah,
    this.posisiAtribusi = Alignment.bottomRight,
    this.tampilkanAtribusi = true,
    this.label = 'Peta',
  });

  /// False di tes widget supaya tidak mengunduh tile dari internet.
  static bool tileAktif = true;

  final MapController controller;
  final LatLng pusatAwal;
  final double zoomAwal;
  final List<Marker> penanda;

  /// Titik-titik garis penghubung (garis lurus, bukan rute jalan).
  final List<LatLng> garis;
  final PositionCallback? onPosisiBerubah;

  /// Letak teks atribusi OSM; pindahkan bila bagian bawah peta tertutup sheet.
  final Alignment posisiAtribusi;

  /// False bila layar memasang [AtribusiOsm] sendiri di tempat yang tidak
  /// tertutup kartu atau sheet. Atribusi tetap wajib terlihat.
  final bool tampilkanAtribusi;

  /// Dibacakan pembaca layar. Geser dan cubit di peta tidak bisa dilakukan
  /// lewat pembaca layar, jadi isi petanya sendiri tidak dibacakan.
  final String label;

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final peta = FlutterMap(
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
        if (garis.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: garis,
                strokeWidth: 4,
                color: AppPalette.of(context).primary,
                pattern: StrokePattern.dashed(segments: const [10, 8]),
              ),
            ],
          ),
        MarkerLayer(markers: penanda),
      ],
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          container: true,
          image: true,
          label: label,
          child: ExcludeSemantics(child: peta),
        ),
        // Atribusi wajib selalu terlihat (lisensi ODbL & kebijakan tile OSM).
        if (tampilkanAtribusi)
          SafeArea(
            child: Align(alignment: posisiAtribusi, child: const AtribusiOsm()),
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
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: p.textPrimary,
            ),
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

/// Penanda lokasi pelanggan / tujuan: pin merah.
Marker penandaTujuan(BuildContext context, LatLng titik) {
  final p = AppPalette.of(context);
  return Marker(
    point: titik,
    width: 44,
    height: 44,
    alignment: Alignment.topCenter,
    child: Icon(AppIconsFill.mapPin, size: 44, color: p.danger),
  );
}

/// Penanda titik jemput Derek: lingkaran hijau (Stitch 7).
Marker penandaJemput(BuildContext context, LatLng titik) => _penandaBulat(
  context,
  titik,
  AppPalette.of(context).success,
  AppIcons.crosshair,
);

/// Penanda tujuan Derek: lingkaran oranye berbendera (Stitch 7).
Marker penandaAntar(BuildContext context, LatLng titik) => _penandaBulat(
  context,
  titik,
  AppPalette.of(context).primary,
  AppIconsFill.flag,
);

Marker _penandaBulat(
  BuildContext context,
  LatLng titik,
  Color warna,
  IconData ikon,
) => Marker(
  point: titik,
  width: 40,
  height: 40,
  child: Container(
    decoration: BoxDecoration(
      color: warna,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
    ),
    child: Icon(ikon, size: 18, color: AppPalette.of(context).surface),
  ),
);

/// Penanda posisi mitra: lingkaran navy berikon, lingkar putih.
Marker penandaMitra(BuildContext context, LatLng titik, {IconData? ikon}) {
  final p = AppPalette.of(context);
  return Marker(
    point: titik,
    width: 40,
    height: 40,
    child: Container(
      decoration: BoxDecoration(
        color: p.navy,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
      ),
      // surface = putih di mode terang, gelap di mode gelap (navy jadi terang).
      child: Icon(ikon ?? AppIconsFill.wrench, size: 18, color: p.surface),
    ),
  );
}

/// Menjaga tujuan & mitra tetap terlihat di peta. Kamera hanya dipaskan
/// ulang bila mitra sudah bergeser sejauh [ambangMeter], supaya peta tidak
/// terus melompat setiap kali posisi baru masuk.
class PemaskanKamera {
  PemaskanKamera(this.peta, {this.ambangMeter = 200});

  final MapController peta;
  final double ambangMeter;
  LatLng? _terakhir;
  LatLng? _tujuanTerakhir;

  void ikuti(LatLng tujuan, LatLng? mitra, {EdgeInsets? padding}) {
    if (mitra == null) return;
    final lama = _terakhir;
    if (lama != null &&
        tujuan == _tujuanTerakhir &&
        const Distance().as(LengthUnit.Meter, lama, mitra) < ambangMeter) {
      return;
    }
    _terakhir = mitra;
    _tujuanTerakhir = tujuan;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        peta.fitCamera(
          CameraFit.coordinates(
            coordinates: [tujuan, mitra],
            padding: padding ?? const EdgeInsets.fromLTRB(60, 100, 60, 60),
            maxZoom: 17,
          ),
        );
      } catch (_) {
        // Peta belum siap (belum ter-render); dicoba lagi di posisi berikutnya.
        _terakhir = null;
      }
    });
  }
}
