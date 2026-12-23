import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/catatan_servis.dart';
import '../../../models/vehicle.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/pilih_jenis_kendaraan.dart';
import '../../../widgets/primary_button.dart';
import 'isian_servis_terakhir.dart';

/// Merek yang paling umum di Indonesia, untuk pilihan di kolom Merek.
const _merekUmum = {
  VehicleType.motor: ['Honda', 'Yamaha', 'Suzuki', 'Kawasaki', 'Vespa'],
  VehicleType.mobil: [
    'Toyota',
    'Daihatsu',
    'Honda',
    'Mitsubishi',
    'Suzuki',
    'Hyundai',
    'Wuling',
  ],
};
const _merekLain = 'Lainnya';

/// Layar 39 Tambah Kendaraan (Stitch 39), juga dipakai untuk mengubah kendaraan
/// ([awal] diisi). Selesai menyimpan, layar ditutup dengan [Vehicle] hasilnya
/// supaya pemanggil bisa memuat ulang Garasi.
class TambahKendaraanScreen extends StatefulWidget {
  const TambahKendaraanScreen({super.key, this.awal, this.jenisAwal});

  final Vehicle? awal;
  final VehicleType? jenisAwal;

  @override
  State<TambahKendaraanScreen> createState() => _TambahKendaraanScreenState();
}

class _TambahKendaraanScreenState extends State<TambahKendaraanScreen> {
  final _kunciForm = GlobalKey<FormState>();
  late VehicleType _jenis;
  late final TextEditingController _merek;
  late final TextEditingController _model;
  late final TextEditingController _tahun;
  late final TextEditingController _plat;
  late final TextEditingController _batasKm;
  late final TextEditingController _kmServis;
  DateTime? _tanggalServis;

  /// Sudah tersimpan, tetapi km servisnya gagal: percobaan berikutnya
  /// mengubah kendaraan ini, bukan menambah yang kedua.
  Vehicle? _tersimpan;

  /// Isi dropdown Merek: merek umum, [_merekLain] (tulis sendiri di [_merek]),
  /// atau null bila belum dipilih.
  String? _pilihanMerek;
  int _jatahTotal = 4;
  int _jatahDipakai = 0;
  late bool _utama;
  late bool _punyaJatah;
  bool _menyimpan = false;
  String? _galat;

  bool get _mengubah => widget.awal != null;

  /// Km servis terakhir hanya ditanyakan selama belum ada catatan yang lebih
  /// tepat: dari servis selesai, atau diisi berbeda per paket di layar 17.
  late final bool _tanyaServis = _catatanLama.every(
    (c) =>
        c.diisiSendiri &&
        c.km == _catatanLama.first.km &&
        c.tanggal == _catatanLama.first.tanggal,
  );

  List<CatatanServis> get _catatanLama =>
      widget.awal?.catatanServis ?? const [];

  @override
  void initState() {
    super.initState();
    final v = widget.awal;
    _jenis = v?.type ?? widget.jenisAwal ?? VehicleType.motor;
    _merek = TextEditingController(text: v?.brand);
    _model = TextEditingController(text: v?.model);
    _tahun = TextEditingController(text: v?.year?.toString());
    _plat = TextEditingController(text: v?.plateNumber);
    _batasKm = TextEditingController(text: v?.freeServiceMaxKm?.toString());
    final servis = _tanyaServis ? _catatanLama.firstOrNull : null;
    _kmServis = TextEditingController(text: servis?.km.toString());
    _tanggalServis = servis?.tanggal;
    if (v != null) {
      _pilihanMerek = _merekUmum[v.type]!.contains(v.brand)
          ? v.brand
          : _merekLain;
      _jatahTotal = v.freeServiceTotal ?? _jatahTotal;
      _jatahDipakai = v.freeServiceUsed;
    }
    _utama = v?.isPrimary ?? false;
    _punyaJatah = v?.punyaJatahGratis ?? false;
  }

  @override
  void dispose() {
    for (final c in [_merek, _model, _tahun, _plat, _batasKm, _kmServis]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    if (!(_kunciForm.currentState?.validate() ?? false)) return;
    final data = DataKendaraan(
      type: _jenis,
      brand: _pilihanMerek == _merekLain ? _merek.text.trim() : _pilihanMerek!,
      model: _model.text.trim(),
      plateNumber: _rapikanPlat(_plat.text),
      year: int.tryParse(_tahun.text.trim()),
      isPrimary: _utama,
      freeServiceTotal: _punyaJatah ? _jatahTotal : null,
      freeServiceUsed: _punyaJatah ? _jatahDipakai : 0,
      freeServiceMaxKm: _punyaJatah ? int.tryParse(_batasKm.text.trim()) : null,
    );
    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      final layanan = context.read<VehicleService>();
      final id = widget.awal?.id ?? _tersimpan?.id;
      final hasil = id != null
          ? await layanan.ubah(id, data)
          : await layanan.tambah(data);
      _tersimpan = hasil;
      if (_servisBerubah) {
        await layanan.simpanServisTerakhir(
          hasil.id,
          km: int.tryParse(_kmServis.text.trim()),
          tanggal: _tanggalServis,
        );
      }
      if (mounted) Navigator.of(context).pop(hasil);
    } catch (e) {
      if (mounted) {
        setState(() {
          _menyimpan = false;
          _galat = pesanError(e);
        });
      }
    }
  }

  bool get _servisBerubah {
    if (!_tanyaServis) return false;
    final lama = _catatanLama.firstOrNull;
    final km = int.tryParse(_kmServis.text.trim());
    // Ganti jenis = paketnya lain, jadi km yang sama dicatat ulang.
    final gantiJenis = widget.awal != null && widget.awal!.type != _jenis;
    return km != lama?.km ||
        _tanggalServis != lama?.tanggal ||
        (gantiJenis && km != null);
  }

  /// "ab1234xy " → "AB1234XY"; spasi ganda dirapikan.
  static String _rapikanPlat(String teks) =>
      teks.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

  static String? _wajib(String? nilai, String pesan) =>
      (nilai == null || nilai.trim().isEmpty) ? pesan : null;

  String? _cekTahun(String? nilai) {
    final teks = nilai?.trim() ?? '';
    if (teks.isEmpty) return null;
    final tahun = int.tryParse(teks);
    final batasAtas = DateTime.now().year + 1;
    if (tahun == null || tahun < 1980 || tahun > batasAtas) {
      return 'Isi tahun antara 1980 dan $batasAtas.';
    }
    return null;
  }

  void _gantiJenis(VehicleType jenis) {
    if (jenis == _jenis) return;
    setState(() {
      _jenis = jenis;
      // Merek motor belum tentu ada di daftar mobil, jadi dipilih ulang.
      final masihAda = _merekUmum[jenis]!.contains(_pilihanMerek);
      if (!masihAda && _pilihanMerek != _merekLain) _pilihanMerek = null;
    });
  }

  void _ubahTotal(int nilai) => setState(() {
    _jatahTotal = nilai;
    if (_jatahDipakai > nilai) _jatahDipakai = nilai;
  });

  String? _cekBatasKm(String? nilai) {
    final teks = nilai?.trim() ?? '';
    if (!_punyaJatah || teks.isEmpty) return null;
    final km = int.tryParse(teks);
    if (km == null || km <= 0) return 'Isi angka km, mis. 10000.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final angka = [FilteringTextInputFormatter.digitsOnly];

    return Scaffold(
      appBar: AppBar(
        title: Text(_mengubah ? 'Ubah Kendaraan' : 'Tambah Kendaraan'),
      ),
      body: Form(
        key: _kunciForm,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            AppSpace.md,
            AppSpace.pageMargin,
            AppSpace.lg,
          ),
          children: [
            if (_galat != null) ...[
              ErrorBanner(pesan: _galat!),
              const SizedBox(height: AppSpace.sm),
            ],
            const FieldLabel('Jenis Kendaraan', pertama: true),
            PilihJenisKendaraan(dipilih: _jenis, onPilih: _gantiJenis),
            const SizedBox(height: AppSpace.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Merek', pertama: true),
                  DropdownButtonFormField<String>(
                    // Kunci per jenis: daftar mereknya berbeda.
                    key: ValueKey(_jenis),
                    initialValue: _pilihanMerek,
                    isExpanded: true,
                    style: text.bodyLarge,
                    hint: const Text('Pilih merek'),
                    items: [
                      for (final m in [..._merekUmum[_jenis]!, _merekLain])
                        DropdownMenuItem(value: m, child: Text(m)),
                    ],
                    onChanged: (m) => setState(() => _pilihanMerek = m),
                    validator: (m) =>
                        m == null ? 'Pilih merek kendaraan.' : null,
                  ),
                  if (_pilihanMerek == _merekLain) ...[
                    const SizedBox(height: AppSpace.xs),
                    TextFormField(
                      controller: _merek,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        hintText: 'Tulis nama merek',
                      ),
                      validator: (v) => _wajib(v, 'Isi merek kendaraan.'),
                    ),
                  ],
                  const FieldLabel('Model'),
                  TextFormField(
                    controller: _model,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: _jenis == VehicleType.motor
                          ? 'Contoh: Beat Street'
                          : 'Contoh: Avanza',
                    ),
                    validator: (v) => _wajib(v, 'Isi model kendaraan.'),
                  ),
                  const FieldLabel('Tahun (opsional)'),
                  TextFormField(
                    controller: _tahun,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      ...angka,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: 'Contoh: 2021'),
                    validator: _cekTahun,
                  ),
                  const FieldLabel('Nomor Polisi'),
                  TextFormField(
                    controller: _plat,
                    textCapitalization: TextCapitalization.characters,
                    style: text.bodyLarge?.copyWith(fontFamily: kFontMono),
                    decoration: InputDecoration(
                      hintText: 'Contoh: AB 1234 XY',
                      helperText: 'Dipakai montir untuk mengenali kendaraanmu',
                      helperStyle: text.bodySmall,
                    ),
                    validator: (v) => _wajib(v, 'Isi nomor polisi.'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (_tanyaServis) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          AppIcons.clockCounterClockwise,
                          size: 22,
                          color: p.brand,
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Text(
                            'Servis Terakhir (opsional)',
                            style: text.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.md),
                    IsianServisTerakhir(
                      km: _kmServis,
                      tanggal: _tanggalServis,
                      onTanggal: (t) => setState(() => _tanggalServis = t),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      'Untuk pengingat servis. Setelah servis lewat MontirGo, '
                      'angkanya diperbarui otomatis.',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _BarisSaklar(
                    ikon: AppIcons.ticket,
                    judul: 'Punya jatah servis gratis dari dealer?',
                    isi: 'Biasanya didapat saat membeli kendaraan baru.',
                    nilai: _punyaJatah,
                    onUbah: (v) => setState(() => _punyaJatah = v),
                  ),
                  if (_punyaJatah) ...[
                    Divider(height: AppSpace.lg, color: p.border),
                    Row(
                      children: [
                        Expanded(
                          child: _Penghitung(
                            label: 'Total servis gratis',
                            nilai: _jatahTotal,
                            min: 1,
                            maks: 20,
                            onUbah: _ubahTotal,
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: _Penghitung(
                            label: 'Sudah dipakai',
                            nilai: _jatahDipakai,
                            min: 0,
                            maks: _jatahTotal,
                            onUbah: (n) => setState(() => _jatahDipakai = n),
                          ),
                        ),
                      ],
                    ),
                    const FieldLabel('Berlaku sampai km (opsional)'),
                    TextFormField(
                      controller: _batasKm,
                      keyboardType: TextInputType.number,
                      inputFormatters: angka,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: 4000',
                        suffixText: 'km',
                      ),
                      validator: _cekBatasKm,
                    ),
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
                          Icon(AppIcons.info, size: 18, color: p.brand),
                          const SizedBox(width: AppSpace.xs),
                          Expanded(
                            child: Text(
                              'Jatah ini dipakai saat booking di Dealer '
                              'Resmi. Sisa: ${_jatahTotal - _jatahDipakai} '
                              'servis.',
                              style: text.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            AppCard(
              child: _BarisSaklar(
                ikon: AppIcons.star,
                judul: 'Jadikan kendaraan utama',
                nilai: _utama,
                onUbah: (v) => setState(() => _utama = v),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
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
              label: _mengubah ? 'Simpan Perubahan' : 'Simpan Kendaraan',
              loadingLabel: 'Menyimpan…',
              isLoading: _menyimpan,
              onPressed: _menyimpan ? null : _simpan,
            ),
          ),
        ),
      ),
    );
  }
}

/// Baris ikon + judul + keterangan + Switch oranye (MASTER.md layar 39).
class _BarisSaklar extends StatelessWidget {
  const _BarisSaklar({
    required this.ikon,
    required this.judul,
    this.isi,
    required this.nilai,
    required this.onUbah,
  });

  final IconData ikon;
  final String judul;
  final String? isi;
  final bool nilai;
  final ValueChanged<bool> onUbah;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      // Seluruh baris bisa diketuk, bukan hanya saklarnya.
      child: InkWell(
        onTap: () => onUbah(!nilai),
        child: Row(
          children: [
            Icon(ikon, size: 22, color: p.brand),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul, style: text.titleSmall),
                  if (isi != null) Text(isi!, style: text.bodySmall),
                ],
              ),
            ),
            Switch(value: nilai, onChanged: onUbah),
          ],
        ),
      ),
    );
  }
}

/// Tombol − angka + (jatah servis gratis).
class _Penghitung extends StatelessWidget {
  const _Penghitung({
    required this.label,
    required this.nilai,
    required this.min,
    required this.maks,
    required this.onUbah,
  });

  final String label;
  final int nilai;
  final int min;
  final int maks;
  final ValueChanged<int> onUbah;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.labelMedium),
        const SizedBox(height: AppSpace.xs),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: p.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Kurangi ${label.toLowerCase()}',
                onPressed: nilai > min ? () => onUbah(nilai - 1) : null,
                icon: const Icon(AppIcons.minus, size: 20),
              ),
              Text(
                '$nilai',
                style: text.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                tooltip: 'Tambah ${label.toLowerCase()}',
                onPressed: nilai < maks ? () => onUbah(nilai + 1) : null,
                icon: const Icon(AppIcons.plus, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
