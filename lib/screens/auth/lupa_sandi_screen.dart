import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../core/validasi.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import '../../widgets/primary_button.dart';

/// Lupa kata sandi: kirim tautan ke email. Tautannya membuka aplikasi ini lagi
/// di layar Kata Sandi Baru.
class LupaSandiScreen extends StatefulWidget {
  const LupaSandiScreen({super.key, this.emailAwal = ''});

  /// Email yang sudah diketik di layar Masuk.
  final String emailAwal;

  @override
  State<LupaSandiScreen> createState() => _LupaSandiScreenState();
}

class _LupaSandiScreenState extends State<LupaSandiScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.emailAwal);
  bool _terkirim = false;
  String? _galat;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _galat = null);
    final galat = await context.read<AuthProvider>().kirimTautanSandi(
      _email.text,
    );
    if (!mounted) return;
    setState(() {
      _galat = galat;
      _terkirim = galat == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();

    // Tautannya baru saja dibuka: layar Kata Sandi Baru ada di AuthGate.
    if (auth.gantiSandi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Kata Sandi')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text(
            _terkirim
                ? 'Bila ${_email.text.trim()} terdaftar, tautan ganti kata '
                      'sandi sudah dikirim ke sana. Buka tautannya di HP ini. '
                      'Periksa juga folder spam.'
                : 'Tulis email akunmu. Kami kirim tautan untuk membuat kata '
                      'sandi baru.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          if (!_terkirim) ...[
            const SizedBox(height: AppSpace.md),
            Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Email', pertama: true),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _kirim(),
                    validator: validasiEmail,
                    decoration: const InputDecoration(
                      hintText: 'nama@email.com',
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_galat != null) ...[
            const SizedBox(height: AppSpace.md),
            ErrorBanner(pesan: _galat!),
          ],
          const SizedBox(height: AppSpace.lg),
          if (_terkirim)
            PrimaryButton(
              label: 'Kembali ke Masuk',
              onPressed: () => Navigator.of(context).pop(),
            )
          else
            PrimaryButton(
              label: 'Kirim Tautan',
              loadingLabel: 'Mengirim…',
              isLoading: auth.sedangProses,
              onPressed: _kirim,
            ),
        ],
      ),
    );
  }
}
