import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/vehicle.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/darurat_provider.dart';
import '../../../providers/lokasi_provider.dart';
import '../../../providers/pesanan_aktif_provider.dart';
import '../../../services/catalog_service.dart';
import '../../../services/order_service.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/rincian_estimasi.dart';
import '../../../widgets/segera_hadir.dart';
import '../pilih_lokasi_screen.dart';
import 'mencari_montir_screen.dart';

/// Layar 4 Panggil Montir Darurat (Stitch 4): lokasi kejadian, jenis
/// kendaraan, keluhan (chip), deskripsi, foto opsional, lalu estimasi biaya.
class DaruratFormScreen extends StatelessWidget {
  const DaruratFormScreen({super.key, required this.lokasi, this.alamat});

  final LatLng lokasi;
  final String? alamat;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DaruratProvider(
        katalog: context.read<CatalogService>(),
        kendaraan: context.read<VehicleService>(),
        pesanan: context.read<OrderService>(),
        lokasi: lokasi,
        alamat: alamat,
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
  bool _mengirim = false;

  Future<void> _ubahLokasi() async {
    final form = context.read<DaruratProvider>();
    final lokasi = context.read<LokasiProvider>();
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(builder: (_) => PilihLokasiScreen(awal: form.lokasi)),
    );
    if (hasil == null) return;
    // Beranda ikut memakai titik baru supaya tidak berbeda dengan pesanan.
    await lokasi.pilihManual(hasil.titik, alamat: hasil.alamat);
    await form.ubahLokasi(hasil.titik, alamat: hasil.alamat);
  }

  Future<void> _pilihSumberFoto() async {
    final sumber = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(AppIcons.camera),
              title: const Text('Ambil dengan Kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(AppIcons.image),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: AppSpace.xs),
          ],
        ),
      ),
    );
    if (sumber != null) await _ambilFoto(sumber);
  }

  Future<void> _ambilFoto(ImageSource sumber) async {
    final form = context.read<DaruratProvider>();
    try {
      // Dikompres di HP: lebar maks. 1280 px, kualitas 70 (desain teknis 3.6).
      final berkas = await ImagePicker().pickImage(
        source: sumber,
        maxWidth: 1280,
        imageQuality: 70,
      );
      if (berkas == null) return;
      form.pasangFoto(await berkas.readAsBytes());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Foto belum bisa diambil. Izinkan akses kamera/galeri, lalu coba lagi.',
          ),
        ),
      );
    }
  }

  Future<void> _cariMontir() async {
    final form = context.read<DaruratProvider>();
    final permintaan = form.permintaan();
    final userId = context.read<AuthProvider>().profile?.id;
    if (permintaan == null || userId == null) return;

    setState(() => _mengirim = true);
    try {
      final hasil = await context.read<OrderService>().buatDarurat(
        permintaan,
        customerId: userId,
      );
      if (!mounted) return;
      context.read<PesananAktifProvider>().perbarui(hasil.order);
      if (hasil.fotoGagal) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Foto gagal diunggah, tapi pesananmu tetap dicarikan montir.',
            ),
          ),
        );
      }
      // Ganti layar: kembali dari Mencari langsung ke Beranda (pesanan sudah dibuat).
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              MencariMontirScreen(order: hasil.order, foto: permintaan.foto),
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
    final form = context.watch<DaruratProvider>();
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);

    Widget isi;
    if (form.memuat) {
      isi = const Center(child: CircularProgressIndicator());
    } else if (form.galatMuat != null && form.daftarPaket.isEmpty) {
      isi = ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          ErrorBanner(pesan: form.galatMuat!),
          const SizedBox(height: AppSpace.md),
          OutlinedButton(onPressed: form.muat, child: const Text('Coba Lagi')),
        ],
      );
    } else {
      final paket = form.paket;
      final estimasi = form.estimasi;
      isi = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.md,
          AppSpace.pageMargin,
          AppSpace.lg,
        ),
        children: [
          _KartuLokasi(alamat: form.alamat, onUbah: _ubahLokasi),
          const FieldLabel('Jenis Kendaraan'),
          _PilihJenis(form: form),
          _PilihKendaraan(form: form),
          const FieldLabel('Pilih Keluhan'),
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              for (final pk in form.daftarPaket)
                _ChipKeluhan(
                  label: pk.namaKendala,
                  dipilih: pk.id == paket?.id,
                  onTap: () => form.pilihPaket(pk),
                ),
            ],
          ),
          if (paket?.description != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text(paket!.description!, style: text.bodySmall),
          ],
          const FieldLabel('Deskripsi Tambahan'),
          TextField(
            onChanged: form.ubahCatatan,
            minLines: 3,
            maxLines: 5,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText:
                  'Contoh: ban belakang kempes di depan minimarket, '
                  'tidak ada tambal ban terdekat.',
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          _Foto(form: form, onPilih: _pilihSumberFoto),
          const SizedBox(height: AppSpace.md),
          if (paket != null && estimasi != null)
            RincianEstimasi(
              namaPaket: paket.namaKendala,
              estimasi: estimasi,
              menghitung: form.menghitungJarak,
              jarakGagal: form.jarakGagal,
            )
          else
            Text(
              'Pilih keluhan untuk melihat estimasi biaya.',
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Panggil Montir Darurat')),
      body: isi,
      bottomNavigationBar: form.memuat
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.pageMargin,
                    vertical: AppSpace.sm,
                  ),
                  child: PrimaryButton(
                    label: 'Cari Montir Terdekat',
                    icon: AppIcons.magnifyingGlass,
                    loadingLabel: 'Mengirim…',
                    isLoading: _mengirim,
                    onPressed: form.siapDikirim && !_mengirim
                        ? _cariMontir
                        : null,
                  ),
                ),
              ),
            ),
    );
  }
}

/// Lokasi kejadian dengan pin merah dan tombol Ubah.
class _KartuLokasi extends StatelessWidget {
  const _KartuLokasi({required this.alamat, required this.onUbah});

  final String? alamat;
  final VoidCallback onUbah;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.dangerTint,
              shape: BoxShape.circle,
            ),
            child: Icon(AppIconsFill.mapPin, size: 22, color: p.danger),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lokasi Kejadian', style: text.bodySmall),
                Text(
                  alamat ?? 'Titik lokasimu di peta',
                  style: text.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(onPressed: onUbah, child: const Text('Ubah')),
        ],
      ),
    );
  }
}

/// Saklar Motor/Mobil: wadah abu-abu, pilihan aktif berupa tombol putih.
class _PilihJenis extends StatelessWidget {
  const _PilihJenis({required this.form});

  final DaruratProvider form;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (final jenis in VehicleType.values) ...[
            if (jenis != VehicleType.values.first)
              const SizedBox(width: AppSpace.xxs),
            Expanded(
              child: Builder(
                builder: (context) {
                  final aktif = form.jenisKendaraan == jenis;
                  return Semantics(
                    selected: aktif,
                    button: true,
                    child: Material(
                      color: aktif ? p.surface : Colors.transparent,
                      elevation: aktif ? 1 : 0,
                      shadowColor: const Color(0x220F172A),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InkWell(
                        onTap: () => form.pilihJenis(jenis),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: SizedBox(
                          height: AppSpace.touchTarget,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                jenis == VehicleType.motor
                                    ? AppIcons.motorcycle
                                    : AppIcons.car,
                                size: 20,
                                color: aktif ? p.brand : p.textSecondary,
                              ),
                              const SizedBox(width: AppSpace.xs),
                              Text(
                                jenis.label,
                                style: text.titleSmall?.copyWith(
                                  color: aktif ? p.navy : p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Kendaraan di Garasi yang sejenis, bila ada: pilih salah satu atau
/// "Kendaraan lain". Garasi kosong → hanya ajakan menambah kendaraan.
class _PilihKendaraan extends StatelessWidget {
  const _PilihKendaraan({required this.form});

  final DaruratProvider form;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    final sejenis = form.garasiSejenis;

    if (form.garasi.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Belum ada kendaraan di Garasi. Pilih jenisnya saja dulu.',
                style: text.bodySmall,
              ),
            ),
            TextButton(
              onPressed: () =>
                  tampilkanSegeraHadir(context, 'Tambah Kendaraan'),
              child: const Text('Tambah Kendaraan'),
            ),
          ],
        ),
      );
    }
    if (sejenis.isEmpty) return const SizedBox.shrink();

    Widget baris({
      required bool dipilih,
      required VoidCallback onTap,
      required Widget isi,
    }) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Semantics(
          selected: dipilih,
          child: AppCard(
            isActive: dipilih,
            onTap: onTap,
            child: Row(
              children: [
                Expanded(child: isi),
                Icon(
                  dipilih ? AppIconsFill.checkCircle : AppIcons.circle,
                  color: dipilih ? p.brand : p.border,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in sejenis)
          baris(
            dipilih: form.kendaraanDipilih?.id == k.id,
            onTap: () => form.pilihKendaraan(k),
            isi: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k.nama, style: text.titleSmall),
                Text(
                  k.plateNumber,
                  style: text.bodySmall?.copyWith(fontFamily: kFontMono),
                ),
              ],
            ),
          ),
        baris(
          dipilih: form.kendaraanDipilih == null,
          onTap: () => form.pilihJenisLain(form.jenisKendaraan),
          isi: Text('Kendaraan lain', style: text.titleSmall),
        ),
      ],
    );
  }
}

/// Chip keluhan (DESIGN.md: filter chip). Dipilih = tint oranye + garis
/// oranye; belum dipilih = putih + garis abu-abu. Tinggi minimal 48dp.
class _ChipKeluhan extends StatelessWidget {
  const _ChipKeluhan({
    required this.label,
    required this.dipilih,
    required this.onTap,
  });

  final String label;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final bentuk = StadiumBorder(
      side: BorderSide(color: dipilih ? p.brand : p.border),
    );
    return Semantics(
      selected: dipilih,
      button: true,
      child: Material(
        color: dipilih ? p.brandTint : p.surface,
        shape: bentuk,
        child: InkWell(
          onTap: onTap,
          customBorder: bentuk,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpace.touchTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: text.titleSmall?.copyWith(
                      color: dipilih ? p.primary : p.navy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto opsional: kotak bergaris putus "Unggah Foto Kerusakan", atau
/// pratinjau foto dengan tombol hapus.
class _Foto extends StatelessWidget {
  const _Foto({required this.form, required this.onPilih});

  final DaruratProvider form;
  final VoidCallback onPilih;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final foto = form.foto;
    if (foto != null) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Image.memory(
              foto,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: AppSpace.xs,
            right: AppSpace.xs,
            child: IconButton.filledTonal(
              tooltip: 'Hapus foto',
              onPressed: () => form.pasangFoto(null),
              icon: const Icon(AppIcons.trash),
            ),
          ),
        ],
      );
    }
    return Semantics(
      button: true,
      label: 'Unggah Foto Kerusakan (opsional)',
      excludeSemantics: true,
      child: CustomPaint(
        // foregroundPainter: garis digambar di atas latar Material.
        foregroundPainter: _GarisPutus(
          warna: p.textSecondary.withValues(alpha: 0.45),
        ),
        child: Material(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: InkWell(
            onTap: onPilih,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: SizedBox(
              height: 88,
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(AppIcons.cameraPlus, size: 26, color: p.textSecondary),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    'Unggah Foto Kerusakan',
                    style: text.titleSmall?.copyWith(color: p.textSecondary),
                  ),
                  Text('Opsional', style: text.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Garis tepi putus-putus 2px dengan sudut membulat.
class _GarisPutus extends CustomPainter {
  const _GarisPutus({required this.warna});

  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    final cat = Paint()
      ..color = warna
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // ui.Path: latlong2 juga punya kelas bernama Path.
    final jalur = ui.Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(AppRadius.lg),
        ),
      );
    const panjang = 6.0;
    const jeda = 4.0;
    for (final ukur in jalur.computeMetrics()) {
      var jarak = 0.0;
      while (jarak < ukur.length) {
        final akhir = math.min(jarak + panjang, ukur.length);
        canvas.drawPath(ukur.extractPath(jarak, akhir), cat);
        jarak = akhir + jeda;
      }
    }
  }

  @override
  bool shouldRepaint(_GarisPutus lama) => lama.warna != warna;
}
