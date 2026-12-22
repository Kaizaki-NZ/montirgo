import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/pengajuan_mitra.dart';
import '../../../models/profile.dart';
import '../../../providers/pendaftaran_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/langkah_pendaftaran.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/status_chip.dart';
import 'alur_pendaftaran.dart';
import 'status_pengajuan_screen.dart';

/// Layar 31 Kuis Kompetensi (intro, langkah 4). Bila kuis sudah lulus,
/// layar ini tinggal mengirim pengajuan.
class KuisScreen extends StatefulWidget {
  const KuisScreen({super.key});

  @override
  State<KuisScreen> createState() => _KuisScreenState();
}

class _KuisScreenState extends State<KuisScreen> {
  bool _memuat = false;
  String? _galat;

  Future<void> _mulai() async {
    final daftar = context.read<PendaftaranProvider>();
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final sesi = await daftar.mulaiKuis();
      if (mounted) gantiLangkah(context, SoalKuisScreen(sesi: sesi));
    } catch (e) {
      if (mounted) {
        setState(() {
          _memuat = false;
          _galat = pesanError(e);
        });
      }
    }
  }

  Future<void> _kirim() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    final galat = await context.read<PendaftaranProvider>().kirimPengajuan();
    if (!mounted) return;
    if (galat == null) {
      gantiLangkah(context, const StatusPengajuanScreen());
    } else {
      setState(() {
        _memuat = false;
        _galat = galat;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final pengajuan = context.watch<PendaftaranProvider>().pengajuan;
    final lulus = pengajuan?.kuisLulus ?? false;
    final berjalan = pengajuan?.kuis.firstOrNull?.masihBerjalan ?? false;
    final sisa = pengajuan?.sisaPercobaan ?? kKuisMaksPercobaan;
    final bolehLagi = pengajuan?.kuisBolehLagi;
    final habis = !lulus && !berjalan && sisa == 0;

    return Scaffold(
      appBar: appBarLangkah('Kuis', 4),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          LangkahPendaftaran(aktif: lulus ? 5 : 4),
          const SizedBox(height: AppSpace.lg),
          Center(
            child: IconTile(
              icon: lulus ? AppIcons.sealCheck : AppIcons.exam,
              size: 96,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            lulus ? 'Kuis sudah lulus' : 'Kuis Kompetensi',
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            lulus
                ? 'Semua langkah selesai. Kirim pengajuanmu untuk diperiksa '
                      'admin.'
                : 'Kuis singkat ini memastikan standar diagnosa dan keamanan '
                      'kerja sebelum kamu menerima order.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (!lulus) ...[
            const SizedBox(height: AppSpace.lg),
            AppCard(
              child: Text(
                '$kKuisJumlahSoal soal • ${kKuisBatasWaktu.inMinutes} menit • '
                'lulus minimal $kKuisMinBenar benar',
                style: text.titleSmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ketentuan Kuis', style: text.titleSmall),
                  const SizedBox(height: AppSpace.sm),
                  const _Ketentuan(
                    AppIcons.shuffle,
                    'Urutan soal dan pilihan jawaban diacak',
                  ),
                  _Ketentuan(
                    AppIcons.arrowCounterClockwise,
                    berjalan
                        ? 'Kuis yang tadi masih berjalan. Lanjutkan sebelum '
                              'waktunya habis.'
                        : 'Sisa $sisa dari $kKuisMaksPercobaan percobaan',
                  ),
                  const _Ketentuan(
                    AppIcons.clock,
                    'Jeda 24 jam bila belum lulus',
                  ),
                  const _Ketentuan(
                    AppIcons.timer,
                    'Waktu tetap berjalan walau aplikasi ditutup',
                  ),
                ],
              ),
            ),
          ],
          if (habis) ...[
            const SizedBox(height: AppSpace.sm),
            const ErrorBanner(
              pesan:
                  'Kesempatan kuis sudah habis. Pendaftaran belum bisa '
                  'dilanjutkan dengan akun ini.',
            ),
          ] else if (!lulus && bolehLagi != null) ...[
            const SizedBox(height: AppSpace.sm),
            _Info(
              'Kuis berikutnya bisa dimulai ${formatTanggalJam(bolehLagi)}.',
            ),
          ],
        ],
      ),
      bottomNavigationBar: BarBawah(
        galat: _galat,
        child: PrimaryButton(
          label: lulus
              ? 'Kirim Pengajuan'
              : berjalan
              ? 'Lanjutkan Kuis'
              : 'Mulai Kuis',
          loadingLabel: lulus ? 'Mengirim…' : 'Menyiapkan soal…',
          isLoading: _memuat,
          onPressed: lulus
              ? _kirim
              : habis || bolehLagi != null
              ? null
              : _mulai,
        ),
      ),
    );
  }
}

class _Ketentuan extends StatelessWidget {
  const _Ketentuan(this.ikon, this.isi);

  final IconData ikon;
  final String isi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 20, color: p.brand),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(isi, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.isi);

  final String isi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: p.navyTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(AppIcons.info, size: 20, color: p.navy),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(isi, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Layar 32 Soal Kuis. Waktu dihitung dari sisa detik server; saat habis,
/// jawaban yang ada langsung dikirim.
class SoalKuisScreen extends StatefulWidget {
  const SoalKuisScreen({super.key, required this.sesi});

  final SesiKuis sesi;

  @override
  State<SoalKuisScreen> createState() => _SoalKuisScreenState();
}

class _SoalKuisScreenState extends State<SoalKuisScreen> {
  late final List<int?> _jawaban = List.filled(widget.sesi.soal.length, null);
  int _nomor = 0;
  Timer? _detik;
  bool _mengirim = false;
  String? _galat;

  Duration get _sisa {
    final sisa = widget.sesi.batas.difference(clock.now());
    return sisa.isNegative ? Duration.zero : sisa;
  }

  @override
  void initState() {
    super.initState();
    _detik = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_sisa == Duration.zero) {
        _detik?.cancel();
        _kirim();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _detik?.cancel();
    super.dispose();
  }

  Future<void> _selesai() async {
    final kosong = _jawaban.where((j) => j == null).length;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kirim jawaban?'),
        content: Text(
          kosong == 0
              ? 'Jawaban tidak bisa diubah setelah dikirim.'
              : '$kosong soal belum dijawab dan akan dihitung salah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Periksa Lagi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (yakin == true && mounted) await _kirim();
  }

  Future<void> _kirim() async {
    if (_mengirim) return;
    // Waktu habis saat dialog terbuka: tutup dialognya dulu.
    Navigator.of(context).popUntil((r) => r is! PopupRoute);
    setState(() {
      _mengirim = true;
      _galat = null;
    });
    try {
      final (hasil, galatKirim) = await context
          .read<PendaftaranProvider>()
          .kirimKuis(widget.sesi.id, _jawaban);
      if (!mounted) return;
      _detik?.cancel();
      gantiLangkah(
        context,
        HasilKuisScreen(hasil: hasil, galatKirim: galatKirim),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mengirim = false;
        _galat = pesanError(e);
      });
    }
  }

  Future<void> _tanyaKeluar() async {
    final keluar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tinggalkan kuis?'),
        content: const Text(
          'Waktu tetap berjalan dan jawabanmu tidak disimpan. Kuis bisa '
          'dilanjutkan selama waktunya belum habis.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjut Mengerjakan'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.of(context).danger,
            ),
            child: const Text('Tinggalkan'),
          ),
        ],
      ),
    );
    if (keluar != true || !mounted) return;
    unawaited(context.read<PendaftaranProvider>().muat());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final soal = widget.sesi.soal[_nomor];
    final jumlah = widget.sesi.soal.length;
    final terakhir = _nomor == jumlah - 1;
    final hampirHabis = _sisa < const Duration(minutes: 2);
    final waktuHabis = _sisa == Duration.zero;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (sudahKeluar, _) {
        if (!sudahKeluar && !_mengirim) _tanyaKeluar();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Soal ${_nomor + 1} dari $jumlah'),
          actions: [
            Center(
              child: StatusChip(
                label: formatSisa(_sisa),
                icon: AppIcons.timer,
                tone: hampirHabis ? ChipTone.danger : ChipTone.navy,
              ),
            ),
            const SizedBox(width: AppSpace.pageMargin),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
              value: (_nomor + 1) / jumlah,
              color: p.brand,
              backgroundColor: p.border,
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _mengirim || waktuHabis,
          child: ListView(
            // Soal baru mulai dari atas.
            key: ValueKey(_nomor),
            padding: const EdgeInsets.all(AppSpace.pageMargin),
            children: [
              Text('Pilih satu jawaban paling tepat.', style: text.bodySmall),
              const SizedBox(height: AppSpace.xs),
              Text(soal.pertanyaan, style: text.titleLarge),
              const SizedBox(height: AppSpace.md),
              for (var i = 0; i < soal.pilihan.length; i++) ...[
                _Pilihan(
                  huruf: 'ABCD'[i],
                  isi: soal.pilihan[i],
                  dipilih: _jawaban[_nomor] == i,
                  onTap: () => setState(() => _jawaban[_nomor] = i),
                ),
                const SizedBox(height: AppSpace.xs),
              ],
            ],
          ),
        ),
        bottomNavigationBar: BarBawah(
          galat: _galat,
          child: waktuHabis || _mengirim
              ? PrimaryButton(
                  label: 'Kirim Ulang Jawaban',
                  loadingLabel: 'Menilai jawaban…',
                  isLoading: _mengirim,
                  onPressed: _kirim,
                )
              : Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _nomor == 0
                            ? null
                            : () => setState(() => _nomor--),
                        child: const FittedBox(child: Text('Sebelumnya')),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: terakhir
                            ? _selesai
                            : () => setState(() => _nomor++),
                        child: FittedBox(
                          child: Text(terakhir ? 'Selesai' : 'Berikutnya'),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Pilihan extends StatelessWidget {
  const _Pilihan({
    required this.huruf,
    required this.isi,
    required this.dipilih,
    required this.onTap,
  });

  final String huruf;
  final String isi;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        selected: dipilih,
        inMutuallyExclusiveGroup: true,
        button: true,
        child: AppCard(
          isActive: dipilih,
          onTap: onTap,
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: dipilih ? p.primary : p.navyTint,
                child: MediaQuery.withNoTextScaling(
                  child: Text(
                    huruf,
                    style: text.titleSmall?.copyWith(
                      color: dipilih ? p.onPrimary : p.navy,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(isi, style: text.bodyMedium)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Layar 33 Hasil Kuis. Bila lulus, pengajuan sudah dikirim ke admin
/// ([galatKirim] berisi pesan bila pengirimannya gagal).
class HasilKuisScreen extends StatelessWidget {
  const HasilKuisScreen({super.key, required this.hasil, this.galatKirim});

  final HasilKuis hasil;
  final String? galatKirim;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final daftar = context.watch<PendaftaranProvider>();
    final lulus = hasil.lulus;
    final terkirim = daftar.status != VerificationStatus.draft;
    final sisa = daftar.pengajuan?.sisaPercobaan ?? 0;
    final bolehLagi = daftar.pengajuan?.kuisBolehLagi;

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil Kuis')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          LangkahPendaftaran(aktif: lulus ? 5 : 4),
          const SizedBox(height: AppSpace.xl),
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: lulus ? p.successTint : p.brandTint,
              ),
              child: Icon(
                lulus ? AppIcons.checkCircle : AppIcons.arrowCounterClockwise,
                size: 48,
                color: lulus ? p.success : p.brand,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            lulus ? 'Selamat, kamu lulus!' : 'Belum lulus',
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.xs),
          Center(
            child: StatusChip(
              label: '${hasil.skor ?? 0}/${hasil.total} (${hasil.persen}%)',
              tone: lulus ? ChipTone.success : ChipTone.brand,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            lulus
                ? terkirim
                      ? 'Pengajuanmu dikirim ke tim MontirGo untuk ditinjau. '
                            'Biasanya maksimal 3 hari kerja.'
                      : 'Tinggal mengirim pengajuanmu ke admin.'
                : sisa == 0
                ? 'Nilai minimal $kKuisMinBenar benar, dan kesempatan kuis '
                      'sudah habis.'
                : 'Nilai minimal $kKuisMinBenar benar. Kamu masih punya $sisa '
                      'percobaan'
                      '${bolehLagi == null ? '.' : ', mulai ${formatTanggalJam(bolehLagi)}.'}',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (lulus && !terkirim && galatKirim != null) ...[
            const SizedBox(height: AppSpace.md),
            ErrorBanner(pesan: galatKirim!),
          ],
        ],
      ),
      bottomNavigationBar: BarBawah(
        child: PrimaryButton(
          label: !lulus
              ? 'Kembali ke Beranda'
              : terkirim
              ? 'Lihat Status Pengajuan'
              : 'Lanjut Mengirim',
          onPressed: () => lulus
              ? gantiLangkah(context, layarPendaftaran(daftar))
              : Navigator.of(context).popUntil((r) => r.isFirst),
        ),
      ),
    );
  }
}
