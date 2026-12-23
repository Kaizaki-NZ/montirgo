import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/onboarding_provider.dart';
import '../../widgets/konfirmasi_keluar.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/segera_hadir.dart';
import '../admin/admin_screen.dart';
import '../auth/login_screen.dart';
import '../auth/sandi_baru_screen.dart';
import '../customer/customer_shell.dart';
import '../onboarding/onboarding_screen.dart';
import '../partner/beranda_mitra_terkunci_screen.dart';
import '../partner/partner_shell.dart';

/// Pintu masuk aplikasi (desain teknis 1.2). Memilih layar berdasarkan
/// onboarding, status login, dan peran akun. Tanpa router package: cukup
/// satu widget yang mendengarkan provider.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!context.watch<OnboardingProvider>().sudahDilihat) {
      return const OnboardingScreen();
    }

    final auth = context.watch<AuthProvider>();
    if (auth.gantiSandi) return const SandiBaruScreen();
    switch (auth.status) {
      case AuthStatus.memuat:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.belumMasuk:
        return const LoginScreen();
      case AuthStatus.gagalMemuatProfil:
        return const _GagalMemuatProfil();
      case AuthStatus.masuk:
        final profil = auth.profile!;
        switch (profil.role) {
          case UserRole.customer:
            return const CustomerShell();
          case UserRole.admin:
            return const AdminScreen();
          case UserRole.partner:
            return profil.isVerifiedPartner
                ? const PartnerShell()
                : const BerandaMitraTerkunciScreen();
        }
    }
  }
}

class _GagalMemuatProfil extends StatelessWidget {
  const _GagalMemuatProfil();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          child: Column(
            children: [
              const Expanded(
                child: SegeraHadir(
                  icon: AppIcons.wifiSlash,
                  judul: 'Data akun gagal dimuat',
                  isi: 'Periksa koneksi internet, lalu coba lagi.',
                ),
              ),
              PrimaryButton(
                label: 'Coba Lagi',
                onPressed: () => context.read<AuthProvider>().muatUlangProfil(),
              ),
              const SizedBox(height: AppSpace.xs),
              TextButton(onPressed: () => konfirmasiKeluar(context), child: const Text('Keluar')),
            ],
          ),
        ),
      ),
    );
  }
}
