import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/validasi.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import '../../widgets/password_field.dart';
import '../../widgets/primary_button.dart';
import 'lupa_sandi_screen.dart';
import 'register_screen.dart';

/// Layar 2 Masuk. Peran tidak dipilih di sini: setelah login, AuthGate
/// otomatis membuka beranda sesuai peran akun.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

/// Tombol mana yang sedang memproses (spinner hanya di tombol itu).
enum _Proses { tidakAda, masuk, demo }

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _sandi = TextEditingController();
  String? _error;
  _Proses _proses = _Proses.tidakAda;

  /// Akun demo yang tombolnya sedang memuat.
  AkunDemo? _demo;

  bool get _sibuk => _proses != _Proses.tidakAda;

  Future<void> _masuk() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    await _jalankan(
      _Proses.masuk,
      () => context.read<AuthProvider>().masuk(_email.text, _sandi.text),
    );
  }

  Future<void> _masukDemo(AkunDemo akun) {
    _demo = akun;
    return _jalankan(
      _Proses.demo,
      () => context.read<AuthProvider>().masukDemo(akun),
    );
  }

  Widget _tombolDemo(String label, AkunDemo akun) => _TombolDemo(
    label: label,
    sedangMemuat: _proses == _Proses.demo && _demo == akun,
    onPressed: _sibuk ? null : () => _masukDemo(akun),
  );

  Future<void> _jalankan(_Proses jenis, Future<String?> Function() aksi) async {
    setState(() {
      _proses = jenis;
      _error = null;
    });
    final error = await aksi();
    // Bila berhasil, AuthGate sudah mengganti layar ini.
    if (!mounted) return;
    setState(() {
      _proses = _Proses.tidakAda;
      _error = error;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _sandi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final error = _error ?? context.watch<AuthProvider>().galatTautan;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Icon(AppIconsFill.wrench, color: p.brand, size: 28),
                const SizedBox(width: AppSpace.xs),
                Text('MontirGo', style: text.titleLarge),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            Text('Masuk', style: text.headlineSmall),
            const SizedBox(height: AppSpace.xxs),
            Text(
              'Masuk untuk memanggil montir atau menerima order.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpace.lg),
            Form(
              key: _form,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FieldLabel('Email', pertama: true),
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
                      validator: validasiSandiMasuk,
                      onSubmitted: (_) => _masuk(),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _sibuk
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      LupaSandiScreen(emailAwal: _email.text.trim()),
                                ),
                              ),
                        child: const Text('Lupa kata sandi?'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: AppSpace.xs),
              ErrorBanner(pesan: error),
            ],
            const SizedBox(height: AppSpace.md),
            PrimaryButton(
              label: 'Masuk',
              loadingLabel: 'Masuk…',
              isLoading: _proses == _Proses.masuk,
              onPressed: _sibuk ? null : _masuk,
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  child: Text('atau', style: text.bodySmall),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            OutlinedButton(
              onPressed: _sibuk
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
                      ),
              child: const Text('Buat Akun Baru'),
            ),
            if (kShowDemoLogin) ...[
              const SizedBox(height: AppSpace.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mau coba dulu?', style: text.titleSmall),
                    const SizedBox(height: AppSpace.xxs),
                    Text('Masuk sekali tekan ke akun contoh.', style: text.bodySmall),
                    const SizedBox(height: AppSpace.sm),
                    Row(
                      children: [
                        Expanded(
                          child: _tombolDemo(
                            'Demo Pelanggan',
                            AkunDemo.pelanggan,
                          ),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Expanded(
                          child: _tombolDemo('Demo Mitra', AkunDemo.mitra),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Row(
                      children: [
                        Expanded(
                          child: _tombolDemo('Demo Derek', AkunDemo.derek),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        // Mitra yang belum terverifikasi (alur pendaftaran).
                        Expanded(
                          child: _tombolDemo(
                            'Demo Mitra Baru',
                            AkunDemo.mitraBaru,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TombolDemo extends StatelessWidget {
  const _TombolDemo({required this.label, required this.sedangMemuat, required this.onPressed});

  final String label;
  final bool sedangMemuat;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs)),
      child: sedangMemuat
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
