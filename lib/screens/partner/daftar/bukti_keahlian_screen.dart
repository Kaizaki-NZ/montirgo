import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/theme.dart';
import '../../../core/validasi.dart';
import '../../../models/pengajuan_mitra.dart';
import '../../../models/profile.dart';
import '../../../models/vehicle.dart';
import '../../../providers/pendaftaran_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/chip_pilihan.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/foto_pendaftaran.dart';
import '../../../widgets/langkah_pendaftaran.dart';
import '../../../widgets/primary_button.dart';
import '../../customer/pilih_lokasi_screen.dart';
import 'alur_pendaftaran.dart';
import 'kuis_screen.dart';

/// Layar 30 Bukti Keahlian (langkah 3). Isinya mengikuti tipe mitra: montir,
/// bengkel, atau derek. [revisi] = dibuka dari layar Perlu Revisi.
class BuktiKeahlianScreen extends StatefulWidget {
  const BuktiKeahlianScreen({super.key, this.revisi = false});

  final bool revisi;

  @override
  State<BuktiKeahlianScreen> createState() => _BuktiKeahlianScreenState();
}

class _BuktiKeahlianScreenState extends State<BuktiKeahlianScreen> {
  late final PartnerType _tipe;
  final _referensi = TextEditingController();
  final _hpReferensi = TextEditingController();
  final _namaBengkel = TextEditingController();
  final _alamat = TextEditingController();
  final _mekanik = TextEditingController();
  final _kapasitas = TextEditingController();
  Set<VehicleType> _spesialisasi = {};
  final _alat = <String>{};
  int? _pengalaman;
  LatLng? _titik;
  String? _jenisDerek;
  bool _menyimpan = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    final daftar = context.read<PendaftaranProvider>();
    _tipe = daftar.tipe;
    final p = daftar.pengajuan;
    if (p == null) return;
    _referensi.text = p.namaReferensi ?? '';
    _hpReferensi.text = p.hpReferensi ?? '';
    _namaBengkel.text = p.namaBengkel ?? '';
    _alamat.text = p.alamatBengkel ?? '';
    _mekanik.text = p.namaMekanik ?? '';
    _kapasitas.text = p.kapasitasDerek?.toString() ?? '';
    _spesialisasi = {...p.spesialisasi};
    _alat.addAll(p.alat);
    final tahun = p.pengalaman;
    if (tahun != null) {
      _pengalaman = kPengalaman.keys.lastWhere((t) => t <= tahun);
    }
    if (p.latBengkel != null && p.lngBengkel != null) {
      _titik = LatLng(p.latBengkel!, p.lngBengkel!);
    }
    _jenisDerek = p.jenisDerek;
  }

  @override
  void dispose() {
    for (final c in [
      _referensi,
      _hpReferensi,
      _namaBengkel,
      _alamat,
      _mekanik,
      _kapasitas,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _kurang(PendaftaranProvider daftar) {
    if (_tipe == PartnerType.bengkel) {
      if (_namaBengkel.text.trim().isEmpty) return 'Isi nama bengkel.';
      if (_alamat.text.trim().isEmpty) return 'Isi alamat bengkel.';
      if (_titik == null) return 'Pilih titik bengkel di peta.';
      if (_mekanik.text.trim().isEmpty) return 'Isi nama mekanik utama.';
    }
    if (_tipe == PartnerType.towing) {
      if (_jenisDerek == null) return 'Pilih jenis derek.';
      final kg = int.tryParse(_kapasitas.text);
      if (kg == null || kg < 100 || kg > 50000) {
        return 'Isi kapasitas angkut antara 100 dan 50.000 kg.';
      }
    } else if (_spesialisasi.isEmpty) {
      return 'Pilih kendaraan yang kamu tangani.';
    }
    if (_pengalaman == null) return 'Pilih lama pengalaman.';
    final hp = _hpReferensi.text.trim();
    if (_tipe == PartnerType.montir && hp.isNotEmpty) {
      final galatHp = validasiNoHp(hp);
      if (galatHp != null) return galatHp;
    }
    for (final s in buktiWajib(_tipe)) {
      final foto = daftar.pengajuan?.foto(s);
      if (foto == null) return 'Unggah ${labelSlot(s)} dulu.';
      if (foto.perluUlang) return 'Unggah ulang ${labelSlot(s)} dulu.';
    }
    return null;
  }

  Future<void> _lanjut() async {
    FocusScope.of(context).unfocus();
    final daftar = context.read<PendaftaranProvider>();
    // Saat revisi, foto diunggah ulang dari layar Perlu Revisi.
    final kurang = _kurang(daftar);
    if (kurang != null && !(widget.revisi && kurang.startsWith('Unggah'))) {
      setState(() => _galat = kurang);
      return;
    }
    setState(() {
      _galat = null;
      _menyimpan = true;
    });
    final montir = _tipe == PartnerType.montir;
    final bengkel = _tipe == PartnerType.bengkel;
    final derek = _tipe == PartnerType.towing;
    final galat = await daftar.simpan(
      IsianPengajuan(
        spesialisasi: derek ? null : _spesialisasi,
        pengalaman: _pengalaman,
        alat: montir ? _alat : null,
        namaReferensi: montir ? _referensi.text : null,
        hpReferensi: montir ? _hpReferensi.text : null,
        namaBengkel: bengkel ? _namaBengkel.text : null,
        alamatBengkel: bengkel ? _alamat.text : null,
        latBengkel: bengkel ? _titik?.latitude : null,
        lngBengkel: bengkel ? _titik?.longitude : null,
        namaMekanik: bengkel ? _mekanik.text : null,
        jenisDerek: _jenisDerek,
        kapasitasDerek: derek ? int.tryParse(_kapasitas.text) : null,
      ),
    );
    if (!mounted) return;
    setState(() {
      _menyimpan = false;
      _galat = galat;
    });
    if (galat != null) return;
    if (widget.revisi) {
      Navigator.of(context).pop();
    } else {
      gantiLangkah(context, const KuisScreen());
    }
  }

  Future<void> _pilihTitik() async {
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(
        builder: (_) =>
            PilihLokasiScreen(awal: _titik, judul: 'Lokasi Bengkel'),
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      _titik = hasil.titik;
      if (_alamat.text.trim().isEmpty && hasil.alamat != null) {
        _alamat.text = hasil.alamat!;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = context.watch<PendaftaranProvider>();

    return Scaffold(
      appBar: widget.revisi
          ? AppBar(title: const Text('Ubah Data Keahlian'))
          : appBarLangkah('Keahlian', 3),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          if (!widget.revisi) ...[
            const LangkahPendaftaran(aktif: 3),
            const SizedBox(height: AppSpace.lg),
          ],
          Text('Bukti Keahlian', style: text.headlineSmall),
          const SizedBox(height: AppSpace.xxs),
          Text(switch (_tipe) {
            PartnerType.montir =>
              'Bukti kerja nyata dan kelengkapan alat memastikan kamu siap '
                  'menangani kendala di lokasi.',
            PartnerType.bengkel =>
              'Data bengkel membantu pelanggan menemukan dan mempercayaimu.',
            PartnerType.towing =>
              'Data truk memastikan kendaraan pelanggan diangkut dengan aman.',
          }, style: text.bodyMedium?.copyWith(color: p.textSecondary)),
          ...switch (_tipe) {
            PartnerType.montir => _isiMontir(context, daftar),
            PartnerType.bengkel => _isiBengkel(context),
            PartnerType.towing => _isiDerek(context),
          },
        ],
      ),
      bottomNavigationBar: BarBawah(
        galat: _galat,
        child: PrimaryButton(
          label: widget.revisi ? 'Simpan' : 'Lanjut ke Kuis',
          loadingLabel: 'Menyimpan…',
          isLoading: _menyimpan,
          onPressed: daftar.adaUnggahan ? null : _lanjut,
        ),
      ),
    );
  }

  List<Widget> _isiMontir(BuildContext context, PendaftaranProvider daftar) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return [
      const FieldLabel('Spesialisasi'),
      _pilihanKendaraan(),
      const FieldLabel('Lama pengalaman'),
      _pilihanPengalaman(),
      const SizedBox(height: AppSpace.md),
      Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: p.brandTint,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: p.brandBorder),
        ),
        child: Row(
          children: [
            Icon(AppIcons.notePencil, color: p.primary),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kode verifikasi kamu: ${daftar.pengajuan?.kodeFoto ?? '–'}',
                    style: text.titleSmall?.copyWith(color: p.primary),
                  ),
                  Text(
                    'Tulis kode ini di kertas dan foto bersama hasil kerjamu '
                    '(foto 1).',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const FieldLabel('Foto hasil kerja (3 foto)'),
      _barisFoto(const [
        ((JenisDokumen.hasilKerja, 1), 'Foto 1 + kode'),
        ((JenisDokumen.hasilKerja, 2), 'Foto 2'),
        ((JenisDokumen.hasilKerja, 3), 'Foto 3'),
      ]),
      const FieldLabel('Peralatan kerja'),
      const KartuDokumen(slot: (JenisDokumen.peralatan, 1)),
      const SizedBox(height: AppSpace.xs),
      Text('Centang alat yang kamu bawa.', style: text.bodySmall),
      const SizedBox(height: AppSpace.xs),
      Wrap(
        spacing: AppSpace.xs,
        runSpacing: AppSpace.xs,
        children: [
          for (final a in kAlatMontir.entries)
            ChipPilihan(
              label: a.value,
              dipilih: _alat.contains(a.key),
              onTap: () => setState(
                () => _alat.contains(a.key)
                    ? _alat.remove(a.key)
                    : _alat.add(a.key),
              ),
            ),
        ],
      ),
      const FieldLabel('Bengkel tempat bekerja sebelumnya (opsional)'),
      TextField(
        controller: _referensi,
        textCapitalization: TextCapitalization.words,
        maxLength: 80,
        decoration: const InputDecoration(
          hintText: 'Nama bengkel',
          counterText: '',
        ),
      ),
      const SizedBox(height: AppSpace.xs),
      TextField(
        controller: _hpReferensi,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(hintText: 'Nomor HP bengkel'),
      ),
    ];
  }

  List<Widget> _isiBengkel(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return [
      const FieldLabel('Nama bengkel'),
      TextField(
        controller: _namaBengkel,
        textCapitalization: TextCapitalization.words,
        maxLength: 60,
        decoration: const InputDecoration(
          hintText: 'Bengkel Maju Jaya',
          counterText: '',
          helperText: 'Nama ini yang dilihat pelanggan setelah disetujui.',
        ),
      ),
      const FieldLabel('Alamat bengkel'),
      TextField(
        controller: _alamat,
        maxLines: 2,
        maxLength: 200,
        decoration: const InputDecoration(
          hintText: 'Nama jalan, nomor, kecamatan',
          counterText: '',
        ),
      ),
      const SizedBox(height: AppSpace.xs),
      OutlinedButton.icon(
        onPressed: _pilihTitik,
        icon: Icon(
          _titik == null ? AppIcons.mapPin : AppIconsFill.checkCircle,
          color: _titik == null ? p.brand : p.success,
        ),
        label: Text(
          _titik == null ? 'Pilih Titik di Peta' : 'Ubah Titik di Peta',
        ),
      ),
      const FieldLabel('Kendaraan yang ditangani'),
      _pilihanKendaraan(),
      const FieldLabel('Mekanik utama'),
      TextField(
        controller: _mekanik,
        textCapitalization: TextCapitalization.words,
        maxLength: 60,
        decoration: const InputDecoration(
          hintText: 'Nama mekanik',
          counterText: '',
        ),
      ),
      const FieldLabel('Pengalaman mekanik'),
      _pilihanPengalaman(),
      const FieldLabel('Foto bengkel'),
      _barisFoto(const [
        ((JenisDokumen.bengkel, 1), 'Depan & papan nama'),
        ((JenisDokumen.bengkel, 2), 'Area kerja'),
      ]),
      const SizedBox(height: AppSpace.xs),
      Text(
        'Kuis di langkah berikutnya cukup dikerjakan satu mekanik.',
        style: text.bodySmall,
      ),
    ];
  }

  List<Widget> _isiDerek(BuildContext context) => [
    const FieldLabel('Jenis derek'),
    Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      children: [
        for (final d in kJenisDerek.entries)
          ChipPilihan(
            label: d.value,
            dipilih: _jenisDerek == d.key,
            onTap: () => setState(() => _jenisDerek = d.key),
          ),
      ],
    ),
    const FieldLabel('Kapasitas angkut'),
    TextField(
      controller: _kapasitas,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      decoration: const InputDecoration(hintText: '3000', suffixText: 'kg'),
    ),
    const FieldLabel('Lama pengalaman'),
    _pilihanPengalaman(),
    const FieldLabel('Foto truk dan peralatan'),
    const KartuDokumen(slot: (JenisDokumen.trukDerek, 1)),
    const SizedBox(height: AppSpace.xs),
    const KartuDokumen(slot: (JenisDokumen.peralatan, 1)),
    const SizedBox(height: AppSpace.xs),
    Text(
      'Peralatan: sling, winch, tali pengikat, dan segitiga pengaman.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];

  Widget _pilihanKendaraan() {
    const keduanya = {VehicleType.motor, VehicleType.mobil};
    return Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      children: [
        for (final (label, isi) in const [
          ('Motor', {VehicleType.motor}),
          ('Mobil', {VehicleType.mobil}),
          ('Keduanya', keduanya),
        ])
          ChipPilihan(
            label: label,
            dipilih:
                _spesialisasi.length == isi.length &&
                _spesialisasi.containsAll(isi),
            onTap: () => setState(() => _spesialisasi = {...isi}),
          ),
      ],
    );
  }

  Widget _pilihanPengalaman() => DropdownButtonFormField<int>(
    initialValue: _pengalaman,
    isExpanded: true,
    hint: const Text('Pilih lama pengalaman'),
    items: [
      for (final t in kPengalaman.entries)
        DropdownMenuItem(value: t.key, child: Text(t.value)),
    ],
    onChanged: (v) => setState(() => _pengalaman = v),
  );

  Widget _barisFoto(List<(SlotFoto, String)> foto) => AppCard(
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (slot, label) in foto) ...[
            if (slot != foto.first.$1) const SizedBox(width: AppSpace.xs),
            Expanded(
              child: KotakFoto(slot: slot, label: label),
            ),
          ],
        ],
      ),
    ),
  );
}
