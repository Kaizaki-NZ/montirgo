import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/theme.dart';
import '../../models/alamat_tersimpan.dart';
import '../../providers/data_pribadi_provider.dart';
import '../../providers/lokasi_provider.dart';
import '../../widgets/bar_bawah.dart';
import '../../widgets/baris_menu.dart';
import '../../widgets/chip_pilihan.dart';
import '../../widgets/field_label.dart';
import '../../widgets/isi_daftar_pribadi.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/segera_hadir.dart';
import 'pilih_lokasi_screen.dart';

const _labelUmum = ['Rumah', 'Kantor', 'Kos'];

IconData ikonAlamat(String label) => switch (label.trim().toLowerCase()) {
  'rumah' || 'kos' => AppIcons.house,
  'kantor' => AppIcons.buildings,
  _ => AppIcons.mapPin,
};

/// Alamat Tersimpan, dibuka dari tab Akun. Tidak ada di Stitch. Isinya muncul
/// sebagai pilihan cepat di layar Pilih Lokasi di Peta.
class AlamatTersimpanScreen extends StatefulWidget {
  const AlamatTersimpanScreen({super.key});

  @override
  State<AlamatTersimpanScreen> createState() => _AlamatTersimpanScreenState();
}

class _AlamatTersimpanScreenState extends State<AlamatTersimpanScreen> {
  @override
  void initState() {
    super.initState();
    // Microtask: muat() bisa memberi tahu pendengar, dan ini di tengah build.
    Future.microtask(context.read<AlamatProvider>().muat);
  }

  void _buka([AlamatTersimpan? awal]) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => UbahAlamatScreen(awal: awal)));

  @override
  Widget build(BuildContext context) => KerangkaDaftarPribadi<AlamatTersimpan>(
    judul: 'Alamat Tersimpan',
    data: context.watch<AlamatProvider>(),
    kosong: const SegeraHadir(
      icon: AppIcons.mapPin,
      judul: 'Belum ada alamat',
      isi:
          'Simpan rumah atau kantormu supaya tidak perlu mencari titiknya '
          'di peta setiap memesan.',
    ),
    keterangan:
        'Muncul sebagai pilihan cepat saat kamu memilih lokasi di peta.',
    labelTambah: 'Tambah Alamat',
    onTambah: _buka,
    baris: (a) => BarisMenu(
      ikon: ikonAlamat(a.label),
      judul: a.label,
      keterangan: a.alamat ?? 'Titik di peta',
      onTap: () => _buka(a),
    ),
  );
}

/// Menambah alamat, atau mengubahnya bila [awal] diisi.
class UbahAlamatScreen extends StatefulWidget {
  const UbahAlamatScreen({super.key, this.awal});

  final AlamatTersimpan? awal;

  @override
  State<UbahAlamatScreen> createState() => _UbahAlamatScreenState();
}

class _UbahAlamatScreenState extends State<UbahAlamatScreen> {
  final _kunciForm = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.awal?.label);
  late final _alamat = TextEditingController(text: widget.awal?.alamat);
  late LatLng? _titik = widget.awal?.titik;
  bool _memproses = false;
  String? _galat;

  @override
  void dispose() {
    _label.dispose();
    _alamat.dispose();
    super.dispose();
  }

  Future<void> _pilihTitik() async {
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(
        builder: (_) => PilihLokasiScreen(
          awal: _titik ?? context.read<LokasiProvider>().posisi,
          judul: 'Titik Alamat',
          labelTombol: 'Pakai Titik Ini',
          denganTersimpan: false,
        ),
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      _titik = hasil.titik;
      _alamat.text = hasil.alamat ?? '';
      _galat = null;
    });
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    if (!(_kunciForm.currentState?.validate() ?? false)) return;
    final titik = _titik;
    if (titik == null) {
      setState(() => _galat = 'Tentukan titiknya di peta dulu.');
      return;
    }
    final alamat = _alamat.text.trim();
    await _jalankan(
      (data) => data.simpan(
        AlamatTersimpan(
          id: widget.awal?.id ?? '',
          label: _label.text.trim(),
          titik: titik,
          alamat: alamat.isEmpty ? null : alamat,
        ),
      ),
    );
  }

  Future<void> _hapus() async {
    final awal = widget.awal!;
    final ya = await konfirmasiHapus(
      context,
      judul: 'Hapus ${awal.label}?',
      isi: 'Pesanan yang sudah memakai alamat ini tidak berubah.',
    );
    if (ya && mounted) await _jalankan((data) => data.hapus(awal));
  }

  Future<void> _jalankan(
    Future<String?> Function(AlamatProvider data) aksi,
  ) async {
    setState(() {
      _memproses = true;
      _galat = null;
    });
    final galat = await aksi(context.read<AlamatProvider>());
    if (!mounted) return;
    if (galat == null) return Navigator.of(context).pop();
    setState(() {
      _memproses = false;
      _galat = galat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final titik = _titik;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.awal == null ? 'Tambah Alamat' : 'Ubah Alamat'),
        actions: [
          if (widget.awal != null)
            IconButton(
              tooltip: 'Hapus alamat',
              onPressed: _memproses ? null : _hapus,
              icon: const Icon(AppIcons.trash),
            ),
        ],
      ),
      body: Form(
        key: _kunciForm,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            const FieldLabel('Nama Alamat', pertama: true),
            Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [
                for (final l in _labelUmum)
                  ChipPilihan(
                    label: l,
                    dipilih: _label.text.trim() == l,
                    onTap: () => setState(() => _label.text = l),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            TextFormField(
              controller: _label,
              maxLength: 30,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Contoh: Rumah Ibu',
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Isi nama alamat, mis. Rumah.'
                  : null,
            ),
            const FieldLabel('Titik di Peta'),
            OutlinedButton.icon(
              onPressed: _pilihTitik,
              icon: Icon(
                titik == null ? AppIcons.mapPin : AppIcons.checkCircle,
              ),
              label: Text(
                titik == null ? 'Pilih di Peta' : 'Titik terpasang, ubah',
              ),
            ),
            const FieldLabel('Alamat dan Patokan (opsional)'),
            TextFormField(
              controller: _alamat,
              minLines: 2,
              maxLines: 4,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Contoh: Jl. Kaliurang Km 5, pagar hijau',
              ),
            ),
            Text(
              'Mitra melihat alamat ini di pesananmu, jadi patokan yang jelas '
              'membantu mereka cepat sampai.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      bottomNavigationBar: BarBawah(
        galat: _galat,
        child: PrimaryButton(
          label: 'Simpan Alamat',
          isLoading: _memproses,
          loadingLabel: 'Menyimpan…',
          onPressed: _simpan,
        ),
      ),
    );
  }
}
