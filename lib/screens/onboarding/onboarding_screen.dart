import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../providers/onboarding_provider.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/primary_button.dart';

/// Layar 1/1b/1c: tiga slide pengenalan, hanya saat aplikasi pertama dibuka.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  const _Slide(this.ikon, this.judul, this.isi);
  final IconData ikon;
  final String judul;
  final String isi;
}

const _slides = [
  _Slide(
    AppIcons.wrench,
    'Mogok di jalan? Tenang.',
    'Panggil montir terdekat ke lokasimu. Estimasi biaya tampil sebelum kamu memesan.',
  ),
  _Slide(
    AppIcons.calendarCheck,
    'Servis berkala tanpa antre',
    'Jadwalkan servis di rumah lewat montir & bengkel MontirGo, atau booking ke dealer resmi.',
  ),
  _Slide(
    AppIcons.mapPin,
    'Pantau sampai selesai',
    'Lihat posisi montir atau derek secara langsung. Uang digitalmu baru diteruskan setelah pekerjaan selesai.',
  ),
];

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _halaman = PageController();
  int _indeks = 0;

  bool get _slideTerakhir => _indeks == _slides.length - 1;

  void _lanjut() {
    if (_slideTerakhir) {
      // AuthGate otomatis pindah ke layar Masuk.
      context.read<OnboardingProvider>().tandaiSelesai();
    } else {
      _halaman.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _halaman.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      context.read<OnboardingProvider>().tandaiSelesai(),
                  child: const Text('Lewati'),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _halaman,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _indeks = i),
                  itemBuilder: (context, i) {
                    final slide = _slides[i];
                    // Di tengah bila muat; bisa digulir saat huruf HP besar
                    // atau layar mendatar.
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            IconTile(icon: slide.ikon, size: 144),
                            const SizedBox(height: AppSpace.xl),
                            Text(
                              slide.judul,
                              style: text.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpace.sm),
                            Text(
                              slide.isi,
                              style: text.bodyLarge?.copyWith(
                                color: p.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Penanda slide: yang aktif lebih panjang & oranye.
              Semantics(
                label: 'Slide ${_indeks + 1} dari ${_slides.length}',
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _indeks ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _indeks ? p.brand : p.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              PrimaryButton(
                label: _slideTerakhir ? 'Mulai Sekarang' : 'Lanjut',
                onPressed: _lanjut,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
