import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/theme.dart';
import '../../../models/pengajuan_mitra.dart';
import '../../../providers/pendaftaran_provider.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/foto_pendaftaran.dart';
import '../../../widgets/langkah_pendaftaran.dart';
import '../../../widgets/primary_button.dart';
import 'alur_pendaftaran.dart';
import 'bukti_keahlian_screen.dart';

/// Layar 29 Dokumen Identitas (langkah 2). Hanya 4 digit terakhir NIK yang
/// disimpan, dan persetujuan data pribadi wajib dicentang sendiri (UU PDP).
class DokumenScreen extends StatefulWidget {
  const DokumenScreen({super.key});

  @override
  State<DokumenScreen> createState() => _DokumenScreenState();
}

class _DokumenScreenState extends State<DokumenScreen> {
  late final _nik = TextEditingController(
    text: context.read<PendaftaranProvider>().pengajuan?.nikAkhir,
  );
  late bool _setuju =
      context.read<PendaftaranProvider>().pengajuan?.setuju ?? false;
  bool _menyimpan = false;
  String? _galat;

  @override
  void dispose() {
    _nik.dispose();
    super.dispose();
  }

  String? _kurang(PendaftaranProvider daftar) {
    for (final s in dokumenWajib(daftar.tipe)) {
      final foto = daftar.pengajuan?.foto(s);
      if (foto == null) return 'Unggah ${labelSlot(s)} dulu.';
      if (foto.perluUlang) return 'Unggah ulang ${labelSlot(s)} dulu.';
    }
    if (!RegExp(r'^\d{4}$').hasMatch(_nik.text)) {
      return 'Isi 4 digit terakhir NIK.';
    }
    if (!_setuju) return 'Centang persetujuan data pribadi untuk melanjutkan.';
    return null;
  }

  Future<void> _lanjut() async {
    FocusScope.of(context).unfocus();
    final daftar = context.read<PendaftaranProvider>();
    final kurang = _kurang(daftar);
    if (kurang != null) {
      setState(() => _galat = kurang);
      return;
    }
    setState(() {
      _galat = null;
      _menyimpan = true;
    });
    final galat = await daftar.simpan(
      IsianPengajuan(nikAkhir: _nik.text, setuju: true),
    );
    if (!mounted) return;
    setState(() {
      _menyimpan = false;
      _galat = galat;
    });
    if (galat == null) gantiLangkah(context, const BuktiKeahlianScreen());
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = context.watch<PendaftaranProvider>();

    return Scaffold(
      appBar: appBarLangkah('Dokumen', 2),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          const LangkahPendaftaran(aktif: 2),
          const SizedBox(height: AppSpace.lg),
          Text('Dokumen Identitas', style: text.headlineSmall),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Verifikasi identitas menjaga keamanan pelanggan dan meningkatkan '
            'kepercayaan order.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          for (final s in dokumenWajib(daftar.tipe)) ...[
            KartuDokumen(slot: s),
            const SizedBox(height: AppSpace.xs),
          ],
          const FieldLabel('4 digit terakhir NIK'),
          TextField(
            controller: _nik,
            keyboardType: TextInputType.number,
            maxLength: 4,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              hintText: '1234',
              counterText: '',
              helperText: 'Nomor NIK lengkap tidak kami simpan.',
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Theme(
            // Tanpa garis pemisah bawaan ExpansionTile.
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: Material(
              color: p.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                side: BorderSide(color: p.border),
              ),
              child: ExpansionTile(
                leading: Icon(AppIcons.medal, color: p.brand),
                title: Text('Dokumen opsional', style: text.titleSmall),
                subtitle: Text(
                  'Mempercepat pemeriksaan bila ada',
                  style: text.bodySmall,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(
                  AppSpace.sm,
                  0,
                  AppSpace.sm,
                  AppSpace.sm,
                ),
                children: [
                  for (final s in dokumenOpsional) ...[
                    KartuDokumen(slot: s, opsional: true),
                    if (s != dokumenOpsional.last)
                      const SizedBox(height: AppSpace.xs),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: p.navyTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.lock, size: 20, color: p.navy),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(
                    'Dokumen hanya bisa dilihat admin MontirGo. Foto KTP dan '
                    'selfie dihapus setelah pengajuan diputuskan.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          CheckboxListTile(
            value: _setuju,
            onChanged: (v) => setState(() {
              _setuju = v ?? false;
              _galat = null;
            }),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Saya setuju data saya diproses untuk verifikasi mitra.',
              style: text.bodyMedium,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _tampilkanPersetujuan(context),
              child: const Text('Baca isi persetujuan'),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BarBawah(
        galat: _galat,
        child: PrimaryButton(
          label: 'Lanjut',
          loadingLabel: 'Menyimpan…',
          isLoading: _menyimpan,
          onPressed: daftar.adaUnggahan ? null : _lanjut,
        ),
      ),
    );
  }
}

void _tampilkanPersetujuan(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Persetujuan data pribadi'),
      content: const SingleChildScrollView(
        child: Text(
          'Saya menyetujui MontirGo memproses data pribadi saya, yaitu nama, '
          'nomor HP, 4 digit terakhir NIK, foto KTP, selfie dengan KTP, SIM, '
          'STNK, dan KIR (bila ada), foto hasil kerja, dan dokumen pendukung '
          'lain yang saya unggah, hanya untuk verifikasi identitas dan '
          'keahlian sebagai mitra serta keamanan layanan.\n\n'
          'Foto disimpan di penyimpanan privat dan hanya bisa dibuka oleh '
          'saya dan admin verifikasi. Foto KTP dan selfie dihapus setelah '
          'pengajuan disetujui, dan semua foto dihapus bila pengajuan '
          'ditolak.\n\n'
          'Saya dapat menarik persetujuan ini dan menghapus data saya kapan '
          'saja lewat Pengaturan, Hapus Akun.\n\n'
          'Versi persetujuan: $kVersiPersetujuan',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}
