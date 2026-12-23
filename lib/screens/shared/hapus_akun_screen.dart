import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/bar_bawah.dart';
import '../../widgets/field_label.dart';

/// Hapus Akun: menjelaskan apa yang hilang dan apa yang tetap disimpan, lalu
/// meminta pengguna mengetik HAPUS. Aturannya ada di database
/// (delete_my_account): ditolak bila masih ada pesanan berjalan.
class HapusAkunScreen extends StatefulWidget {
  const HapusAkunScreen({super.key});

  @override
  State<HapusAkunScreen> createState() => _HapusAkunScreenState();
}

class _HapusAkunScreenState extends State<HapusAkunScreen> {
  static const _kataKunci = 'HAPUS';

  final _konfirmasi = TextEditingController();
  String? _galat;

  bool get _yakin => _konfirmasi.text.trim().toUpperCase() == _kataKunci;

  @override
  void dispose() {
    _konfirmasi.dispose();
    super.dispose();
  }

  Future<void> _hapus() async {
    FocusScope.of(context).unfocus();
    setState(() => _galat = null);
    final navigator = Navigator.of(context);
    final pesan = ScaffoldMessenger.of(context);
    final galat = await context.read<AuthProvider>().hapusAkun();
    if (galat == null) {
      navigator.popUntil((r) => r.isFirst); // AuthGate menampilkan Masuk
      pesan.showSnackBar(
        const SnackBar(content: Text('Akun dan data pribadimu sudah dihapus.')),
      );
    } else if (mounted) {
      setState(() => _galat = galat);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    final mitra = auth.profile?.role == UserRole.partner;
    final memproses = auth.sedangProses;

    return PopScope(
      canPop: !memproses,
      child: Scaffold(
        appBar: AppBar(title: const Text('Hapus Akun')),
        body: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            Text(
              'Akun yang dihapus tidak bisa dikembalikan.',
              style: text.titleMedium,
            ),
            const SizedBox(height: AppSpace.md),
            _Daftar(
              judul: 'Yang dihapus',
              ikon: AppIcons.trash,
              warna: p.danger,
              isi: [
                'Nama, nomor HP, dan email',
                if (mitra) ...[
                  'Dokumen pendaftaran dan hasil kuis',
                  'Layanan, posisi, dan status mitra',
                ] else
                  'Kendaraan, alamat tersimpan, kontak darurat, dan mitra favorit',
                'Isi chat dan foto yang kamu kirim',
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            _Daftar(
              judul: 'Yang tetap disimpan tanpa identitasmu',
              ikon: AppIcons.receipt,
              warna: p.navy,
              isi: const [
                'Catatan transaksi: layanan, tanggal, dan harga, karena juga '
                    'milik pihak lain di pesanan itu',
                'Rating yang pernah diberikan, tanpa komentarnya',
              ],
            ),
            const FieldLabel('Ketik HAPUS untuk melanjutkan'),
            TextField(
              controller: _konfirmasi,
              enabled: !memproses,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: _kataKunci),
            ),
          ],
        ),
        bottomNavigationBar: BarBawah(
          galat: _galat,
          child: FilledButton(
            onPressed: _yakin && !memproses ? _hapus : null,
            style: FilledButton.styleFrom(
              backgroundColor: p.danger,
              foregroundColor: p.surface,
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(memproses ? 'Menghapus…' : 'Hapus Akun Selamanya'),
          ),
        ),
      ),
    );
  }
}

class _Daftar extends StatelessWidget {
  const _Daftar({
    required this.judul,
    required this.ikon,
    required this.warna,
    required this.isi,
  });

  final String judul;
  final IconData ikon;
  final Color warna;
  final List<String> isi;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 20, color: warna),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(judul, style: text.titleSmall)),
            ],
          ),
          for (final baris in isi)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text('• $baris', style: text.bodyMedium),
            ),
        ],
      ),
    );
  }
}
