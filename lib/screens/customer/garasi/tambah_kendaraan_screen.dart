import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/vehicle.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/pilih_jenis_kendaraan.dart';
import '../../../widgets/primary_button.dart';

/// Layar 39 Tambah Kendaraan, juga dipakai untuk mengubah kendaraan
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
  late final TextEditingController _jatah;
  late final TextEditingController _batasKm;
  late bool _utama;
  late bool _punyaJatah;
  bool _menyimpan = false;
  String? _galat;

  bool get _mengubah => widget.awal != null;

  @override
  void initState() {
    super.initState();
    final v = widget.awal;
    _jenis = v?.type ?? widget.jenisAwal ?? VehicleType.motor;
    _merek = TextEditingController(text: v?.brand);
    _model = TextEditingController(text: v?.model);
    _tahun = TextEditingController(text: v?.year?.toString());
    _plat = TextEditingController(text: v?.plateNumber);
    _jatah = TextEditingController(text: v?.freeServiceTotal?.toString());
    _batasKm = TextEditingController(text: v?.freeServiceMaxKm?.toString());
    _utama = v?.isPrimary ?? false;
    _punyaJatah = v?.punyaJatahGratis ?? false;
  }

  @override
  void dispose() {
    for (final c in [_merek, _model, _tahun, _plat, _jatah, _batasKm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    if (!(_kunciForm.currentState?.validate() ?? false)) return;
    final data = DataKendaraan(
      type: _jenis,
      brand: _merek.text.trim(),
      model: _model.text.trim(),
      plateNumber: _rapikanPlat(_plat.text),
      year: int.tryParse(_tahun.text.trim()),
      isPrimary: _utama,
      freeServiceTotal: _punyaJatah ? int.tryParse(_jatah.text.trim()) : null,
      freeServiceMaxKm: _punyaJatah ? int.tryParse(_batasKm.text.trim()) : null,
    );
    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      final layanan = context.read<VehicleService>();
      final hasil = _mengubah
          ? await layanan.ubah(widget.awal!.id, data)
          : await layanan.tambah(data);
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

  String? _cekJatah(String? nilai) {
    if (!_punyaJatah) return null;
    final jumlah = int.tryParse(nilai?.trim() ?? '');
    if (jumlah == null || jumlah < 1 || jumlah > 10) {
      return 'Isi jumlah jatah 1–10 kali.';
    }
    final terpakai = widget.awal?.freeServiceUsed ?? 0;
    if (jumlah < terpakai) return 'Sudah terpakai $terpakai kali.';
    return null;
  }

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
            PilihJenisKendaraan(
              dipilih: _jenis,
              onPilih: (j) => setState(() => _jenis = j),
            ),
            const FieldLabel('Merek'),
            TextFormField(
              controller: _merek,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: _jenis == VehicleType.motor
                    ? 'Contoh: Honda'
                    : 'Contoh: Toyota',
              ),
              validator: (v) => _wajib(v, 'Isi merek kendaraan.'),
            ),
            const FieldLabel('Model'),
            TextFormField(
              controller: _model,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: _jenis == VehicleType.motor
                    ? 'Contoh: Beat'
                    : 'Contoh: Avanza',
              ),
              validator: (v) => _wajib(v, 'Isi model kendaraan.'),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('Tahun (opsional)'),
                      TextFormField(
                        controller: _tahun,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          ...angka,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(hintText: '2022'),
                        validator: _cekTahun,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('Plat Nomor'),
                      TextFormField(
                        controller: _plat,
                        textCapitalization: TextCapitalization.characters,
                        style: text.bodyLarge?.copyWith(fontFamily: kFontMono),
                        decoration: const InputDecoration(
                          hintText: 'AB 1234 XY',
                        ),
                        validator: (v) => _wajib(v, 'Isi plat nomor.'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            AppCard(
              child: Column(
                children: [
                  _BarisSaklar(
                    ikon: AppIcons.star,
                    judul: 'Jadikan kendaraan utama',
                    isi: 'Dipilih otomatis saat kamu memesan.',
                    nilai: _utama,
                    onUbah: (v) => setState(() => _utama = v),
                  ),
                  Divider(height: AppSpace.lg, color: p.border),
                  _BarisSaklar(
                    ikon: AppIcons.gift,
                    judul: 'Punya jatah servis gratis',
                    isi: 'Dari dealer saat kendaraan masih baru.',
                    nilai: _punyaJatah,
                    onUbah: (v) => setState(() => _punyaJatah = v),
                  ),
                  if (_punyaJatah)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xs),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const FieldLabel('Jumlah jatah (kali)'),
                                TextFormField(
                                  controller: _jatah,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: angka,
                                  decoration: const InputDecoration(
                                    hintText: '4',
                                  ),
                                  validator: _cekJatah,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const FieldLabel('Batas km (opsional)'),
                                TextFormField(
                                  controller: _batasKm,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: angka,
                                  decoration: const InputDecoration(
                                    hintText: '10000',
                                  ),
                                  validator: _cekBatasKm,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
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
    required this.isi,
    required this.nilai,
    required this.onUbah,
  });

  final IconData ikon;
  final String judul;
  final String isi;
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
                  Text(isi, style: text.bodySmall),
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
