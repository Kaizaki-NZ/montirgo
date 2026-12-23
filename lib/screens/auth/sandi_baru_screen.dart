import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../core/validasi.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import '../../widgets/password_field.dart';
import '../../widgets/primary_button.dart';

/// Kata Sandi Baru: dibuka dari tautan "Lupa kata sandi" di email.
class SandiBaruScreen extends StatefulWidget {
  const SandiBaruScreen({super.key});

  @override
  State<SandiBaruScreen> createState() => _SandiBaruScreenState();
}

class _SandiBaruScreenState extends State<SandiBaruScreen> {
  final _form = GlobalKey<FormState>();
  final _sandi = TextEditingController();
  String? _galat;

  @override
  void dispose() {
    _sandi.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _galat = null);
    // Bila berhasil, AuthGate mengganti layar ini dengan Beranda.
    final galat = await context.read<AuthProvider>().simpanSandiBaru(
      _sandi.text,
    );
    if (mounted) setState(() => _galat = galat);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Kata Sandi Baru')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text(
            'Buat kata sandi baru untuk akunmu. Minimal 8 karakter.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Kata sandi baru'),
                PasswordField(
                  controller: _sandi,
                  validator: validasiSandiBaru,
                  autofillHints: const [AutofillHints.newPassword],
                  onSubmitted: (_) => _simpan(),
                ),
              ],
            ),
          ),
          if (_galat != null) ...[
            const SizedBox(height: AppSpace.md),
            ErrorBanner(pesan: _galat!),
          ],
          const SizedBox(height: AppSpace.lg),
          PrimaryButton(
            label: 'Simpan Kata Sandi',
            loadingLabel: 'Menyimpan…',
            isLoading: auth.sedangProses,
            onPressed: _simpan,
          ),
          const SizedBox(height: AppSpace.xs),
          TextButton(
            onPressed: auth.sedangProses ? null : auth.keluar,
            child: const Text('Batal dan keluar'),
          ),
        ],
      ),
    );
  }
}
