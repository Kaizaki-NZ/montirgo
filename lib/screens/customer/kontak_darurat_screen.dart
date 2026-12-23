import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/theme.dart';
import '../../core/validasi.dart';
import '../../models/kontak_darurat.dart';
import '../../providers/data_pribadi_provider.dart';
import '../../widgets/bar_bawah.dart';
import '../../widgets/baris_menu.dart';
import '../../widgets/field_label.dart';
import '../../widgets/isi_daftar_pribadi.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/segera_hadir.dart';

/// Kontak Darurat, dibuka dari tab Akun dan dari sheet Keamanan (layar 15).
class KontakDaruratScreen extends StatefulWidget {
  const KontakDaruratScreen({super.key});

  @override
  State<KontakDaruratScreen> createState() => _KontakDaruratScreenState();
}

class _KontakDaruratScreenState extends State<KontakDaruratScreen> {
  @override
  void initState() {
    super.initState();
    // Microtask: muat() bisa memberi tahu pendengar, dan ini di tengah build.
    Future.microtask(context.read<KontakDaruratProvider>().muat);
  }

  void _buka([KontakDarurat? awal]) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => UbahKontakScreen(awal: awal)));

  @override
  Widget build(BuildContext context) => KerangkaDaftarPribadi<KontakDarurat>(
    judul: 'Kontak Darurat',
    data: context.watch<KontakDaruratProvider>(),
    kosong: const SegeraHadir(
      icon: AppIcons.addressBook,
      judul: 'Belum ada kontak darurat',
      isi:
          'Tambahkan keluarga atau teman supaya lokasimu bisa dikirim ke '
          'mereka lewat tombol SOS saat pesanan berjalan.',
    ),
    keterangan:
        'Hanya kamu yang bisa melihat kontak ini. Mereka tidak dihubungi '
        'sebelum kamu menekan tombolnya.',
    labelTambah: 'Tambah Kontak',
    onTambah: _buka,
    baris: (k) => BarisMenu(
      ikon: AppIcons.user,
      judul: k.nama,
      keterangan: k.hp,
      onTap: () => _buka(k),
    ),
  );
}

/// Menambah kontak, atau mengubahnya bila [awal] diisi.
class UbahKontakScreen extends StatefulWidget {
  const UbahKontakScreen({super.key, this.awal});

  final KontakDarurat? awal;

  @override
  State<UbahKontakScreen> createState() => _UbahKontakScreenState();
}

class _UbahKontakScreenState extends State<UbahKontakScreen> {
  final _kunciForm = GlobalKey<FormState>();
  late final _nama = TextEditingController(text: widget.awal?.nama);
  late final _hp = TextEditingController(text: widget.awal?.hp);
  bool _memproses = false;
  String? _galat;

  @override
  void dispose() {
    _nama.dispose();
    _hp.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    if (!(_kunciForm.currentState?.validate() ?? false)) return;
    await _jalankan(
      (data) => data.simpan(
        KontakDarurat(
          id: widget.awal?.id ?? '',
          nama: _nama.text.trim(),
          hp: _hp.text.replaceAll(RegExp(r'[\s-]'), ''),
        ),
      ),
    );
  }

  Future<void> _hapus() async {
    final awal = widget.awal!;
    final ya = await konfirmasiHapus(
      context,
      judul: 'Hapus ${awal.nama}?',
      isi: 'Kontak ini tidak akan muncul lagi di tombol SOS.',
    );
    if (ya && mounted) await _jalankan((data) => data.hapus(awal));
  }

  Future<void> _jalankan(
    Future<String?> Function(KontakDaruratProvider data) aksi,
  ) async {
    setState(() {
      _memproses = true;
      _galat = null;
    });
    final galat = await aksi(context.read<KontakDaruratProvider>());
    if (!mounted) return;
    if (galat == null) return Navigator.of(context).pop();
    setState(() {
      _memproses = false;
      _galat = galat;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.awal == null ? 'Tambah Kontak' : 'Ubah Kontak'),
      actions: [
        if (widget.awal != null)
          IconButton(
            tooltip: 'Hapus kontak',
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
          const FieldLabel('Nama', pertama: true),
          TextFormField(
            controller: _nama,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: 'Contoh: Ibu',
              counterText: '',
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Isi nama kontaknya.' : null,
          ),
          const FieldLabel('Nomor HP'),
          TextFormField(
            controller: _hp,
            keyboardType: TextInputType.phone,
            // Tombol Simpan tertutup papan ketik, jadi tombol selesai menyimpan.
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _simpan(),
            decoration: const InputDecoration(hintText: '081234567890'),
            validator: (v) => (v ?? '').trim().isEmpty
                ? 'Isi nomor HP kontaknya.'
                : validasiNoHp(v),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            'Pakai nomor yang punya WhatsApp, karena lokasimu dikirim lewat '
            'WhatsApp.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    bottomNavigationBar: BarBawah(
      galat: _galat,
      child: PrimaryButton(
        label: 'Simpan Kontak',
        isLoading: _memproses,
        loadingLabel: 'Menyimpan…',
        onPressed: _simpan,
      ),
    ),
  );
}
