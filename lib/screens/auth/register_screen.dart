import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../core/validasi.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import '../../widgets/password_field.dart';
import '../../widgets/primary_button.dart';
import '../shared/kebijakan_privasi_screen.dart';

/// Layar 2b Daftar. Peran dipilih di sini (bukan saat Masuk).
/// Untuk mitra ini Langkah 1 dari 4; dokumen, keahlian, dan kuis menyusul (M6).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _noHp = TextEditingController();
  final _email = TextEditingController();
  final _sandi = TextEditingController();

  UserRole _peran = UserRole.customer;
  PartnerType _tipeMitra = PartnerType.montir;
  bool _setuju = false;
  String? _error;

  bool get _mitra => _peran == UserRole.partner;

  Future<void> _daftar() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    if (!_setuju) {
      setState(() => _error = 'Centang persetujuan Kebijakan Privasi untuk melanjutkan.');
      return;
    }
    setState(() => _error = null);

    final auth = context.read<AuthProvider>();
    final hasil = await auth.daftar(
      email: _email.text,
      kataSandi: _sandi.text,
      namaLengkap: _nama.text,
      noHp: _noHp.text,
      peran: _peran,
      tipeMitra: _mitra ? _tipeMitra : null,
    );
    if (!mounted) return;

    if (hasil == null) {
      // Langsung masuk: kembali ke AuthGate yang sudah menampilkan beranda.
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else if (hasil == kPesanKonfirmasiEmail) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cek email kamu'),
          content: const Text(kPesanKonfirmasiEmail),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti')),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } else {
      setState(() => _error = hasil);
    }
  }

  @override
  void dispose() {
    _nama.dispose();
    _noHp.dispose();
    _email.dispose();
    _sandi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final sedangProses = context.watch<AuthProvider>().sedangProses;

    return Scaffold(
      appBar: AppBar(title: const Text('Buat Akun')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.pageMargin,
          AppSpace.pageMargin,
          AppSpace.pageMargin + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const FieldLabel('Daftar sebagai', pertama: true),
          _PilihanPeran(
            ikon: AppIcons.user,
            judul: 'Pelanggan',
            keterangan: 'Panggil montir, jadwalkan servis berkala, dan pesan derek.',
            terpilih: !_mitra,
            onTap: () => setState(() => _peran = UserRole.customer),
          ),
          const SizedBox(height: AppSpace.xs),
          _PilihanPeran(
            ikon: AppIcons.wrench,
            judul: 'Mitra',
            keterangan: 'Terima order sebagai montir, bengkel, atau derek.',
            terpilih: _mitra,
            onTap: () => setState(() => _peran = UserRole.partner),
          ),

          if (_mitra) ...[
            const FieldLabel('Tipe mitra'),
            Wrap(
              spacing: AppSpace.xs,
              children: [
                for (final tipe in PartnerType.values)
                  ChoiceChip(
                    label: Text(tipe.label),
                    selected: _tipeMitra == tipe,
                    onSelected: (_) => setState(() => _tipeMitra = tipe),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.info, size: 18, color: p.textSecondary),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(
                    'Langkah 1 dari 4: Akun. Setelah ini kamu melengkapi dokumen, bukti keahlian, '
                    'dan kuis. Order bisa diterima setelah akun diverifikasi admin.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ],

          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(_tipeMitra == PartnerType.bengkel && _mitra ? 'Nama pemilik' : 'Nama lengkap'),
                  TextFormField(
                    controller: _nama,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.next,
                    validator: validasiNama,
                    decoration: const InputDecoration(hintText: 'Sesuai KTP'),
                  ),
                  const FieldLabel('Nomor HP'),
                  TextFormField(
                    controller: _noHp,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    textInputAction: TextInputAction.next,
                    validator: validasiNoHp,
                    decoration: const InputDecoration(hintText: '081234567890'),
                  ),
                  const FieldLabel('Email'),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    validator: validasiEmail,
                    decoration: const InputDecoration(hintText: 'nama@email.com'),
                  ),
                  const FieldLabel('Kata sandi'),
                  PasswordField(
                    controller: _sandi,
                    validator: validasiSandiBaru,
                    autofillHints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => _daftar(),
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  Text('Minimal 8 karakter.', style: text.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          CheckboxListTile(
            value: _setuju,
            onChanged: (v) => setState(() {
              _setuju = v ?? false;
              _error = null;
            }),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Saya setuju data saya diproses sesuai Kebijakan Privasi.',
              style: text.bodyMedium,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const KebijakanPrivasiScreen()),
              ),
              child: const Text('Baca Kebijakan Privasi'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.md),
            ErrorBanner(pesan: _error!),
          ],
          const SizedBox(height: AppSpace.lg),
          PrimaryButton(
            label: 'Buat Akun',
            loadingLabel: 'Membuat akun…',
            isLoading: sedangProses,
            onPressed: _daftar,
          ),
        ],
      ),
    );
  }
}

/// Kartu pilihan peran. Yang terpilih memakai kartu aktif (tint + tepi oranye).
class _PilihanPeran extends StatelessWidget {
  const _PilihanPeran({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.terpilih,
    required this.onTap,
  });

  final IconData ikon;
  final String judul;
  final String keterangan;
  final bool terpilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Semantics(
      selected: terpilih,
      button: true,
      child: AppCard(
        isActive: terpilih,
        onTap: onTap,
        child: Row(
          children: [
            Icon(ikon, color: terpilih ? p.brand : p.textSecondary, size: 28),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul, style: text.titleMedium),
                  Text(keterangan, style: text.bodySmall),
                ],
              ),
            ),
            Icon(
              terpilih ? AppIconsFill.checkCircle : AppIcons.circle,
              color: terpilih ? p.brand : p.border,
            ),
          ],
        ),
      ),
    );
  }
}
