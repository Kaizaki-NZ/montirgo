import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';

/// Alasan batal pelanggan saat masih mencari montir (layar 25).
const alasanBatalMencari = [
  'Terlalu lama menunggu',
  'Masalah sudah teratasi',
  'Salah pilih lokasi',
  'Lainnya',
];

/// Alasan batal pelanggan setelah mitra menerima. [mitra]: "Montir"/"Derek".
List<String> alasanBatalDitangani(String mitra) => [
  '$mitra terlalu lama datang',
  'Masalah sudah teratasi',
  'Salah pilih lokasi',
  'Lainnya',
];

/// Alasan batal pelanggan untuk Servis Berkala yang belum berangkat.
const alasanBatalServis = [
  'Jadwal saya berubah',
  'Mau pilih mitra lain',
  'Salah pilih paket atau lokasi',
  'Lainnya',
];

/// Alasan mitra menolak permintaan Servis Berkala.
const alasanTolakServis = [
  'Jadwal saya sudah penuh',
  'Lokasi terlalu jauh',
  'Alat atau suku cadang tidak tersedia',
  'Lainnya',
];

/// Alasan mitra membatalkan order yang sudah diterima.
const alasanBatalMitra = [
  'Kendaraan saya bermasalah',
  'Lokasi terlalu jauh / tidak terjangkau',
  'Tidak bisa menghubungi pelanggan',
  'Lainnya',
];

/// Konfirmasi batal dengan alasan wajib (layar 25). Mengembalikan alasan,
/// atau null bila pengguna memilih "Tidak, Lanjutkan".
Future<String?> tampilkanDialogBatal(
  BuildContext context, {
  String judul = 'Batalkan pesanan?',
  String isi =
      'Pencarian montir dihentikan. Kamu tidak dikenai biaya. Pilih alasannya:',
  List<String> daftarAlasan = alasanBatalMencari,
  String labelTidak = 'Tidak, Lanjutkan',
  String labelYa = 'Ya, Batalkan',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _DialogBatal(
      judul: judul,
      isi: isi,
      daftarAlasan: daftarAlasan,
      labelTidak: labelTidak,
      labelYa: labelYa,
    ),
  );
}

class _DialogBatal extends StatefulWidget {
  const _DialogBatal({
    required this.judul,
    required this.isi,
    required this.daftarAlasan,
    required this.labelTidak,
    required this.labelYa,
  });

  final String judul;
  final String isi;
  final List<String> daftarAlasan;
  final String labelTidak;
  final String labelYa;

  @override
  State<_DialogBatal> createState() => _DialogBatalState();
}

class _DialogBatalState extends State<_DialogBatal> {
  String? _pilihan;
  final _lainnya = TextEditingController();

  @override
  void dispose() {
    _lainnya.dispose();
    super.dispose();
  }

  String? get _alasan {
    if (_pilihan == null) return null;
    if (_pilihan != 'Lainnya') return _pilihan;
    final teks = _lainnya.text.trim();
    return teks.isEmpty ? null : teks;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpace.pageMargin),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 358),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.judul, style: text.headlineSmall),
              const SizedBox(height: AppSpace.xxs),
              Text(
                widget.isi,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: AppSpace.md),
              RadioGroup<String>(
                groupValue: _pilihan,
                onChanged: (v) => setState(() => _pilihan = v),
                child: Column(
                  children: [
                    for (final a in widget.daftarAlasan) ...[
                      _PilihanAlasan(
                        teks: a,
                        dipilih: _pilihan == a,
                        onTap: () => setState(() => _pilihan = a),
                      ),
                      const SizedBox(height: AppSpace.xs),
                    ],
                  ],
                ),
              ),
              if (_pilihan == 'Lainnya')
                TextField(
                  controller: _lainnya,
                  autofocus: true,
                  maxLength: 200,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(hintText: 'Tulis alasanmu'),
                ),
              const SizedBox(height: AppSpace.xs),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(widget.labelTidak),
              ),
              const SizedBox(height: AppSpace.xxs),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: p.danger,
                  minimumSize: const Size.fromHeight(AppSpace.touchTarget),
                  textStyle: text.labelLarge,
                ),
                onPressed: _alasan == null
                    ? null
                    : () => Navigator.of(context).pop(_alasan),
                child: Text(widget.labelYa),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Satu alasan batal: kotak bergaris, dipilih = garis & tint oranye.
class _PilihanAlasan extends StatelessWidget {
  const _PilihanAlasan({
    required this.teks,
    required this.dipilih,
    required this.onTap,
  });

  final String teks;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final bentuk = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(color: dipilih ? p.brand : p.border),
    );
    return Material(
      color: dipilih ? p.brandTint : p.surface,
      shape: bentuk,
      child: InkWell(
        onTap: onTap,
        customBorder: bentuk,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpace.touchTarget),
          child: Row(
            children: [
              Radio<String>(value: teks),
              Expanded(
                child: Text(
                  teks,
                  style: dipilih
                      ? text.titleSmall
                      : text.bodyMedium?.copyWith(color: p.navy),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
