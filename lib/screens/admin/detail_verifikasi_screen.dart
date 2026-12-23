import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/pengajuan_mitra.dart';
import '../../models/profile.dart';
import '../../providers/verifikasi_provider.dart';
import '../../services/pendaftaran_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/bar_bawah.dart';
import '../../widgets/field_label.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/status_chip.dart';

/// Layar 38 Detail Verifikasi: admin memeriksa foto, data keahlian, dan
/// hasil kuis, lalu menyetujui, meminta revisi, atau menolak.
class DetailVerifikasiScreen extends StatefulWidget {
  const DetailVerifikasiScreen({super.key, required this.pengajuan});

  final PengajuanMitra pengajuan;

  @override
  State<DetailVerifikasiScreen> createState() => _DetailVerifikasiScreenState();
}

class _DetailVerifikasiScreenState extends State<DetailVerifikasiScreen> {
  final _catatan = TextEditingController();
  final _tercentang = <String>{};
  final _fotoUlang = <String>{};
  bool _proses = false;
  String? _galat;

  @override
  void dispose() {
    _catatan.dispose();
    super.dispose();
  }

  List<String> _pemeriksaan(PartnerType tipe) => [
    'Wajah di selfie cocok dengan KTP',
    if (tipe == PartnerType.bengkel)
      'Papan nama cocok dengan nama bengkel'
    else
      'Nama KTP dan SIM sama, STNK sesuai',
    if (tipe == PartnerType.montir)
      'Kode ${widget.pengajuan.kodeFoto} terlihat di foto 1',
    if (tipe == PartnerType.towing) 'Pelat truk cocok dengan STNK dan KIR',
    'Dokumen terbaca dan masih berlaku',
  ];

  /// Peringatan lama tidak berlaku lagi begitu isiannya diubah.
  void _hapusGalat([_]) {
    if (_galat != null) setState(() => _galat = null);
  }

  Future<void> _putuskan(VerificationStatus keputusan) async {
    FocusScope.of(context).unfocus();
    final profil = widget.pengajuan.profil!;
    final catatan = _catatan.text.trim();
    final setuju = keputusan == VerificationStatus.verified;
    final String? kurang = setuju
        ? _fotoUlang.isNotEmpty
              ? 'Ada foto yang ditandai untuk diunggah ulang. Pilih Minta '
                    'Revisi, atau hapus tandanya.'
              : _tercentang.length < _pemeriksaan(profil.partnerType!).length
              ? 'Centang semua pemeriksaan identitas dulu.'
              : null
        : catatan.isEmpty
        ? 'Tulis catatan untuk mitra dulu.'
        : null;
    if (kurang != null) {
      setState(() => _galat = kurang);
      return;
    }
    _hapusGalat();

    final (judul, isi, tombol) = switch (keputusan) {
      VerificationStatus.verified => (
        'Setujui ${profil.fullName}?',
        'Mitra bisa langsung menerima order dalam masa percobaan. Foto KTP '
            'dan selfie dihapus permanen.',
        'Setujui',
      ),
      VerificationStatus.needsRevision => (
        'Minta revisi?',
        _fotoUlang.isEmpty
            ? 'Mitra akan membaca catatanmu dan bisa mengubah data '
                  'keahliannya.'
            : 'Mitra akan membaca catatanmu dan diminta mengunggah ulang '
                  '${_fotoUlang.length} foto.',
        'Minta Revisi',
      ),
      _ => (
        'Tolak pengajuan?',
        'Mitra bisa mendaftar lagi setelah 7 hari. Semua fotonya dihapus '
            'permanen.',
        'Tolak',
      ),
    };
    final yakin = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(judul),
        content: Text(isi),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: keputusan == VerificationStatus.rejected
                ? TextButton.styleFrom(
                    foregroundColor: AppPalette.of(context).danger,
                  )
                : null,
            child: Text(tombol),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() {
      _proses = true;
      _galat = null;
    });
    final hasil = await context.read<VerifikasiProvider>().putuskan(
      widget.pengajuan,
      keputusan,
      catatan: catatan.isEmpty ? null : catatan,
      perluUlang: keputusan == VerificationStatus.needsRevision
          ? _fotoUlang
          : const {},
    );
    if (!mounted) return;
    if (hasil.galat != null) {
      setState(() {
        _proses = false;
        _galat = hasil.galat;
      });
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasil.fotoTersisa
              ? 'Keputusan tersimpan, tetapi fotonya belum terhapus. Buka '
                    'lagi pengajuan ini untuk menghapusnya.'
              : switch (keputusan) {
                  VerificationStatus.verified =>
                    '${profil.fullName} disetujui.',
                  VerificationStatus.needsRevision =>
                    'Permintaan revisi terkirim.',
                  _ => 'Pengajuan ditolak.',
                },
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _hapusSisa(PengajuanMitra pengajuan) async {
    setState(() {
      _proses = true;
      _galat = null;
    });
    final galat = await context.read<VerifikasiProvider>().hapusSisaFoto(
      pengajuan,
    );
    if (!mounted) return;
    setState(() {
      _proses = false;
      _galat = galat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final pengajuan =
        context.watch<VerifikasiProvider>().cari(widget.pengajuan.id) ??
        widget.pengajuan;
    final profil = pengajuan.profil!;
    final tipe = profil.partnerType!;
    final status = profil.verificationStatus;
    // Selama diproses tombolnya tetap ada walau daftar sudah dimuat ulang.
    final menunggu =
        _proses || status == VerificationStatus.pendingVerification;
    final sisa = VerifikasiProvider.fotoHarusDihapus(pengajuan, status);
    final identitas = {for (final s in dokumenWajib(tipe)) s.$1};
    final fotoIdentitas = [
      for (final d in pengajuan.dokumen)
        if (identitas.contains(d.jenis) ||
            d.jenis == JenisDokumen.sertifikat ||
            d.jenis == JenisDokumen.nib)
          d,
    ]..sort(_urutkan);
    final fotoBukti = [
      for (final d in pengajuan.dokumen)
        if (!fotoIdentitas.contains(d)) d,
    ]..sort(_urutkan);
    final kuis = pengajuan.kuisTerbaik;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Verifikasi')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text(profil.fullName, style: text.headlineSmall),
          const SizedBox(height: AppSpace.xxs),
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(label: tipe.label, tone: ChipTone.navy),
              if (pengajuan.dikirim != null)
                Text(
                  'Masuk ${formatLalu(pengajuan.dikirim!)}',
                  style: text.bodySmall,
                ),
              if (profil.phone != null)
                Text('HP ${profil.phone}', style: text.bodySmall),
            ],
          ),
          if (pengajuan.catatanAdmin != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              'Catatan terakhir: ${pengajuan.catatanAdmin}',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          _Bagian(
            judul: 'Identitas',
            children: [
              _Baris(
                'NIK',
                pengajuan.nikAkhir == null
                    ? '–'
                    : '•••• •••• •••• ${pengajuan.nikAkhir}',
              ),
              const SizedBox(height: AppSpace.sm),
              _kisiFoto(fotoIdentitas, menunggu),
              if (menunggu) ...[
                const SizedBox(height: AppSpace.xs),
                for (final c in _pemeriksaan(tipe))
                  CheckboxListTile(
                    value: _tercentang.contains(c),
                    onChanged: _proses
                        ? null
                        : (v) {
                            _hapusGalat();
                            setState(
                              () => v ?? false
                                  ? _tercentang.add(c)
                                  : _tercentang.remove(c),
                            );
                          },
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(c, style: text.bodyMedium),
                  ),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          _Bagian(
            judul: 'Bukti Keahlian',
            chip: tipe == PartnerType.montir
                ? StatusChip(label: 'Kode ${pengajuan.kodeFoto}')
                : null,
            children: [
              ..._dataKeahlian(pengajuan, tipe),
              const SizedBox(height: AppSpace.sm),
              _kisiFoto(fotoBukti, menunggu),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (kuis != null)
            _Bagian(
              judul: 'Kuis ${kuis.skor ?? 0}/${kuis.total} (${kuis.persen}%)',
              chip: StatusChip(
                label: kuis.lulus ? 'Lulus' : 'Belum lulus',
                tone: kuis.lulus ? ChipTone.success : ChipTone.danger,
              ),
              children: [
                for (final k in kKategoriKuis.entries)
                  if (kuis.perKategori[k.key] case final benar?)
                    _BarKategori(k.value, benar),
                Text(
                  'Percobaan ke-${pengajuan.kuis.length - pengajuan.kuis.indexOf(kuis)}',
                  style: text.bodySmall,
                ),
              ],
            ),
          if (menunggu) ...[
            const FieldLabel('Catatan untuk mitra'),
            TextField(
              controller: _catatan,
              enabled: !_proses,
              onChanged: _hapusGalat,
              maxLines: 3,
              minLines: 2,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Contoh: foto SIM buram, mohon foto ulang.',
                helperText: 'Wajib diisi untuk revisi atau penolakan.',
              ),
            ),
          ] else if (sisa.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Text(
              '${sisa.length} foto seharusnya sudah dihapus setelah '
              'keputusan ini.',
              style: text.bodyMedium,
            ),
          ],
        ],
      ),
      bottomNavigationBar: menunggu
          ? BarBawah(
              galat: _galat,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrimaryButton(
                    label: 'Setujui',
                    icon: AppIcons.sealCheck,
                    isLoading: _proses,
                    loadingLabel: 'Menyimpan…',
                    onPressed: () => _putuskan(VerificationStatus.verified),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _proses
                              ? null
                              : () => _putuskan(VerificationStatus.rejected),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.danger,
                            side: BorderSide(color: p.danger),
                          ),
                          child: const FittedBox(child: Text('Tolak')),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _proses
                              ? null
                              : () =>
                                    _putuskan(VerificationStatus.needsRevision),
                          child: const FittedBox(child: Text('Minta Revisi')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          : sisa.isEmpty
          ? null
          : BarBawah(
              galat: _galat,
              child: PrimaryButton(
                label: 'Hapus Sisa Foto',
                icon: AppIcons.trash,
                onPressed: () => _hapusSisa(pengajuan),
              ),
            ),
    );
  }

  static int _urutkan(DokumenMitra a, DokumenMitra b) {
    final jenis = a.jenis.index.compareTo(b.jenis.index);
    return jenis != 0 ? jenis : a.slot.compareTo(b.slot);
  }

  List<Widget> _dataKeahlian(PengajuanMitra a, PartnerType tipe) {
    final pengalaman = a.pengalaman;
    return [
      if (tipe == PartnerType.bengkel) ...[
        _Baris('Bengkel', a.namaBengkel ?? '–'),
        _Baris('Alamat', a.alamatBengkel ?? '–'),
        _Baris('Mekanik', a.namaMekanik ?? '–'),
      ],
      if (tipe == PartnerType.towing) ...[
        _Baris('Jenis derek', kJenisDerek[a.jenisDerek] ?? '–'),
        _Baris(
          'Kapasitas',
          a.kapasitasDerek == null ? '–' : '${a.kapasitasDerek} kg',
        ),
      ] else
        _Baris(
          'Spesialisasi',
          a.spesialisasi.isEmpty
              ? '–'
              : a.spesialisasi.map((v) => v.label).join(', '),
        ),
      _Baris(
        'Pengalaman',
        pengalaman == null ? '–' : labelPengalaman(pengalaman),
      ),
      if (tipe == PartnerType.montir) ...[
        _Baris(
          'Alat',
          a.alat.isEmpty
              ? '–'
              : a.alat.map((t) => kAlatMontir[t] ?? t).join(', '),
        ),
        if (a.namaReferensi != null || a.hpReferensi != null)
          _Baris(
            'Referensi',
            [a.namaReferensi, a.hpReferensi].nonNulls.join(' • '),
          ),
      ],
    ];
  }

  Widget _kisiFoto(List<DokumenMitra> foto, bool menunggu) {
    if (foto.isEmpty) {
      return Text(
        'Foto sudah dihapus setelah keputusan.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    return LayoutBuilder(
      builder: (context, batas) {
        final lebar = (batas.maxWidth - AppSpace.sm) / 2;
        return Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            for (final d in foto)
              SizedBox(
                width: lebar,
                child: _FotoDokumen(
                  key: ValueKey(d.id),
                  dokumen: d,
                  ditandai: _fotoUlang.contains(d.id),
                  onTandai: menunggu && !_proses
                      ? () {
                          _hapusGalat();
                          setState(
                            () => _fotoUlang.contains(d.id)
                                ? _fotoUlang.remove(d.id)
                                : _fotoUlang.add(d.id),
                          );
                        }
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Bagian extends StatelessWidget {
  const _Bagian({required this.judul, required this.children, this.chip});

  final String judul;
  final Widget? chip;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(judul, style: Theme.of(context).textTheme.titleMedium),
              ?chip,
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          ...children,
        ],
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris(this.label, this.nilai);

  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Expanded(flex: 3, child: Text(nilai, style: text.bodyMedium)),
        ],
      ),
    );
  }
}

/// Nilai satu kategori kuis (tiap kategori 5 soal).
class _BarKategori extends StatelessWidget {
  const _BarKategori(this.nama, this.benar);

  static const _perKategori = 5;

  final String nama;
  final int benar;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(nama, style: text.bodyMedium)),
                Text('$benar/$_perKategori', style: text.titleSmall),
              ],
            ),
            const SizedBox(height: AppSpace.xxs),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: benar / _perKategori,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                color: p.brand,
                backgroundColor: p.border,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu foto pengajuan. Diunduh dengan akses admin (tanpa tautan yang bisa
/// disebarkan) dan hanya disimpan di memori selama layar terbuka.
class _FotoDokumen extends StatefulWidget {
  const _FotoDokumen({
    super.key,
    required this.dokumen,
    required this.ditandai,
    this.onTandai,
  });

  final DokumenMitra dokumen;
  final bool ditandai;

  /// Null = keputusan sudah dibuat, foto hanya bisa dilihat.
  final VoidCallback? onTandai;

  @override
  State<_FotoDokumen> createState() => _FotoDokumenState();
}

class _FotoDokumenState extends State<_FotoDokumen> {
  Future<Uint8List?>? _isi;

  @override
  void initState() {
    super.initState();
    if (!widget.dokumen.contoh) _isi = _unduh();
  }

  Future<Uint8List?> _unduh() async {
    try {
      return await context.read<PendaftaranService>().unduhFoto(
        widget.dokumen.path,
      );
    } catch (_) {
      return null;
    }
  }

  void _perbesar(Uint8List foto, String label) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(label)),
          body: InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.memory(foto)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final label = labelSlot(widget.dokumen.slotFoto);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            height: 112,
            width: double.infinity,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: widget.ditandai ? p.danger : p.border,
                width: widget.ditandai ? 2 : 1,
              ),
            ),
            color: p.surfaceSubtle,
            child: widget.dokumen.contoh
                ? _pengganti(widget.dokumen.jenis.ikon, 'Contoh, tanpa foto')
                : FutureBuilder(
                    future: _isi,
                    builder: (context, hasil) {
                      if (hasil.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final foto = hasil.data;
                      if (foto == null) {
                        return InkWell(
                          onTap: () => setState(() => _isi = _unduh()),
                          child: _pengganti(
                            AppIcons.arrowsClockwise,
                            'Gagal dimuat. Ketuk untuk coba lagi',
                          ),
                        );
                      }
                      return Semantics(
                        button: true,
                        label: '$label. Ketuk untuk memperbesar.',
                        child: GestureDetector(
                          onTap: () => _perbesar(foto, label),
                          child: Image.memory(
                            foto,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => _pengganti(
                              AppIcons.warningCircle,
                              'Foto rusak',
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
        const SizedBox(height: AppSpace.xxs),
        Text(label, style: text.labelMedium),
        if (widget.onTandai != null)
          TextButton.icon(
            onPressed: widget.onTandai,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              foregroundColor: widget.ditandai ? p.danger : null,
            ),
            icon: Icon(
              widget.ditandai ? AppIcons.x : AppIcons.arrowCounterClockwise,
              size: 18,
            ),
            label: Text(widget.ditandai ? 'Batal foto ulang' : 'Foto ulang'),
          ),
      ],
    );
  }

  Widget _pengganti(IconData ikon, String isi) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.xs),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(ikon, color: p.navy),
          const SizedBox(height: AppSpace.xxs),
          Flexible(
            child: Text(
              isi,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
