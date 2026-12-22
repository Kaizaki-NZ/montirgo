import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/estimasi.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../models/service_package.dart';
import '../../models/vehicle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/layanan_mitra_provider.dart';
import '../../providers/mitra_provider.dart';
import '../../services/catalog_service.dart';
import '../../services/mitra_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/bar_bawah.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/primary_button.dart';

/// Membuka Layanan & Tarif dari tab Akun. [MitraProvider] ada di dalam
/// PartnerShell, jadi dibaca di sini sebelum layar baru ditumpuk di atasnya.
void bukaLayananTarif(BuildContext context, Profile profil) {
  final beranda = context.read<MitraProvider>();
  final auth = context.read<AuthProvider>();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LayananTarifScreen(
        profil: profil,
        onTersimpan: (baru, paket) {
          auth.perbaruiProfil(baru);
          beranda.perbaruiLayanan(baru, paket);
        },
      ),
    ),
  );
}

/// Layar 41: layanan yang dikerjakan mitra dan radius kerjanya. Tarif
/// ditetapkan platform, jadi hanya ditampilkan.
class LayananTarifScreen extends StatelessWidget {
  const LayananTarifScreen({
    super.key,
    required this.profil,
    required this.onTersimpan,
  });

  final Profile profil;
  final void Function(Profile profil, Set<String> paket) onTersimpan;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LayananMitraProvider(
        katalog: context.read<CatalogService>(),
        mitra: context.read<MitraService>(),
        profil: profil,
      )..muat(),
      child: _Isi(onTersimpan: onTersimpan),
    );
  }
}

class _Isi extends StatefulWidget {
  const _Isi({required this.onTersimpan});

  final void Function(Profile profil, Set<String> paket) onTersimpan;

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  String? _galatSimpan;

  Future<void> _simpan(LayananMitraProvider form) async {
    setState(() => _galatSimpan = null);
    final paket = form.paketDipilih;
    final galat = await form.simpan();
    if (galat == null) widget.onTersimpan(form.profil, paket);
    if (!mounted) return;
    if (galat != null) {
      setState(() => _galatSimpan = galat);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Layanan dan radius kerja disimpan.')),
    );
    Navigator.of(context).pop();
  }

  Future<void> _tanyaBuang() async {
    final buang = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Pilihan layananmu belum disimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjut Mengatur'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.of(context).danger,
            ),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    if (buang == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<LayananMitraProvider>();
    final text = Theme.of(context).textTheme;
    final siap = !form.memuat && form.galatMuat == null;
    final kurang = siap ? form.kurang : null;
    final galat = _galatSimpan;

    return PopScope(
      canPop: !form.menyimpan && !form.berubah,
      onPopInvokedWithResult: (sudahKeluar, _) {
        if (!sudahKeluar && !form.menyimpan) _tanyaBuang();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Layanan & Tarif'),
          // Header navy seperti layar Akun Mitra.
          backgroundColor: AppPalette.light.navy,
          foregroundColor: Colors.white,
          titleTextStyle: text.headlineSmall?.copyWith(color: Colors.white),
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        body: form.memuat
            ? const Center(child: CircularProgressIndicator())
            : form.galatMuat != null
            ? _GagalMuat(pesan: form.galatMuat!, onCobaLagi: form.muat)
            : AbsorbPointer(
                absorbing: form.menyimpan,
                child: _Formulir(form: form),
              ),
        bottomNavigationBar: !siap
            ? null
            : BarBawah(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (kurang != null || galat != null) ...[
                      ErrorBanner(pesan: kurang ?? galat!),
                      const SizedBox(height: AppSpace.sm),
                    ],
                    PrimaryButton(
                      label: 'Simpan Perubahan',
                      isLoading: form.menyimpan,
                      loadingLabel: 'Menyimpan…',
                      onPressed: form.berubah && kurang == null
                          ? () => _simpan(form)
                          : null,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _GagalMuat extends StatelessWidget {
  const _GagalMuat({required this.pesan, required this.onCobaLagi});

  final String pesan;
  final VoidCallback onCobaLagi;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.pageMargin),
      children: [
        ErrorBanner(pesan: pesan),
        const SizedBox(height: AppSpace.md),
        OutlinedButton(onPressed: onCobaLagi, child: const Text('Coba Lagi')),
      ],
    );
  }
}

class _Formulir extends StatelessWidget {
  const _Formulir({required this.form});

  final LayananMitraProvider form;

  @override
  Widget build(BuildContext context) {
    const jarak = SizedBox(height: AppSpace.md);
    final contoh = form.contoh;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.pageMargin),
      children: [
        _InfoTarif(derek: form.derek),
        jarak,
        _KartuKendaraan(form: form),
        jarak,
        _KartuLayanan(form: form),
        jarak,
        _KartuRadius(form: form),
        if (contoh != null) ...[jarak, _KartuPendapatan(contoh: contoh)],
      ],
    );
  }
}

class _InfoTarif extends StatelessWidget {
  const _InfoTarif({required this.derek});

  final bool derek;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: p.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.brandBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.info, size: 20, color: p.brand),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              'Tarif ditetapkan MontirGo supaya adil untuk pelanggan. '
              '${derek ? 'Kamu mengatur kendaraan dan radius kerja.' : 'Kamu memilih layanan yang dikerjakan.'}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuKendaraan extends StatelessWidget {
  const _KartuKendaraan({required this.form});

  final LayananMitraProvider form;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Jenis Kendaraan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              for (final jenis in VehicleType.values) ...[
                if (jenis != VehicleType.values.first)
                  const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _TombolKendaraan(
                    jenis: jenis,
                    dipilih: form.kendaraan.contains(jenis),
                    onTap: () => form.ubahKendaraan(jenis),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Boleh dipilih dua-duanya, jadi memakai tanda centang.
class _TombolKendaraan extends StatelessWidget {
  const _TombolKendaraan({
    required this.jenis,
    required this.dipilih,
    required this.onTap,
  });

  final VehicleType jenis;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final sudut = BorderRadius.circular(AppRadius.md);
    final warna = dipilih ? p.primary : p.textSecondary;
    return Semantics(
      checked: dipilih,
      child: Material(
        color: dipilih ? p.brandTint : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: sudut,
          side: BorderSide(color: dipilih ? p.brand : p.border),
        ),
        child: InkWell(
          borderRadius: sudut,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpace.touchTarget),
            // Mengecil bila huruf HP dibesarkan di layar sempit.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Icon(
                    dipilih
                        ? AppIconsFill.checkCircle
                        : jenis == VehicleType.motor
                        ? AppIcons.motorcycle
                        : AppIcons.car,
                    size: 20,
                    color: warna,
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    jenis.label,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: warna),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KartuLayanan extends StatelessWidget {
  const _KartuLayanan({required this.form});

  final LayananMitraProvider form;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final perJenis = <ServiceType, List<LayananKatalog>>{};
    for (final l in form.layanan) {
      perJenis.putIfAbsent(l.jenis, () => []).add(l);
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            form.derek ? 'Tarif' : 'Layanan yang Saya Kerjakan',
            style: text.titleMedium,
          ),
          for (final MapEntry(key: jenis, value: daftar)
              in perJenis.entries) ...[
            if (!form.derek) ...[
              const SizedBox(height: AppSpace.md),
              Text(jenis.label, style: text.bodySmall),
            ],
            for (final (i, l) in daftar.indexed) ...[
              if (i > 0) Divider(height: 1, color: p.border),
              _BarisLayanan(form: form, layanan: l),
            ],
          ],
        ],
      ),
    );
  }
}

class _BarisLayanan extends StatelessWidget {
  const _BarisLayanan({required this.form, required this.layanan});

  final LayananMitraProvider form;
  final LayananKatalog layanan;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final terkunci = form.terkunci(layanan);
    final nyala = form.menyala(layanan);

    // Satu harga per baris supaya motor dan mobil mudah dibandingkan.
    final harga = [
      for (final jenis in VehicleType.values)
        if (layanan.paket[jenis] case final paket?
            when form.kendaraan.isEmpty || form.kendaraan.contains(jenis))
          '${jenis.label} ${formatRupiah(paket.basePrice)}'
              '${form.derek ? ' + ${formatRupiah(paket.pricePerKm)}/km' : ''}',
    ];

    final isi = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    layanan.nama,
                    style: text.titleSmall?.copyWith(
                      color: terkunci ? p.textSecondary : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (terkunci)
                    Text(
                      'Terbuka setelah masa percobaan',
                      style: text.bodySmall,
                    )
                  else
                    Wrap(
                      spacing: AppSpace.sm,
                      children: [
                        for (final h in harga)
                          Text(
                            h,
                            style: text.bodySmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            if (terkunci)
              Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Icon(
                  AppIcons.lockSimple,
                  size: 20,
                  color: p.textSecondary,
                ),
              )
            else if (!form.derek) ...[
              const SizedBox(width: AppSpace.xs),
              Switch(
                value: nyala,
                onChanged: (nilai) => form.ubahLayanan(layanan, nilai),
              ),
            ],
          ],
        ),
      ),
    );
    if (terkunci || form.derek) return MergeSemantics(child: isi);
    return MergeSemantics(
      child: InkWell(
        onTap: () => form.ubahLayanan(layanan, !nyala),
        child: isi,
      ),
    );
  }
}

class _KartuRadius extends StatelessWidget {
  const _KartuRadius({required this.form});

  final LayananMitraProvider form;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Area Kerja', style: text.titleMedium),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Expanded(
                child: Text('Radius terima order', style: text.bodyMedium),
              ),
              Text(
                '${form.radius} km',
                style: text.titleMedium?.copyWith(color: p.primary),
              ),
            ],
          ),
          SliderTheme(
            // Tanpa titik per km; nilainya sudah tertulis di atas.
            data: SliderThemeData(
              tickMarkShape: SliderTickMarkShape.noTickMark,
            ),
            child: Slider(
              value: form.radius.toDouble(),
              min: kRadiusMitraMinKm.toDouble(),
              max: kRadiusMitraMaxKm.toDouble(),
              divisions: kRadiusMitraMaxKm - kRadiusMitraMinKm,
              activeColor: p.brand,
              inactiveColor: p.border,
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              semanticFormatterCallback: (nilai) =>
                  '${nilai.round()} kilometer',
              onChanged: (nilai) => form.ubahRadius(nilai.round()),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$kRadiusMitraMinKm km', style: text.bodySmall),
              Text('$kRadiusMitraMaxKm km', style: text.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            form.derek
                ? 'Dihitung dari posisimu ke lokasi jemput. Biaya per km '
                      'dihitung dari lokasi jemput ke tujuan.'
                : 'Pelanggan juga membayar biaya jarak Darurat '
                      '${formatRupiah(kTarifDaruratPerKm)}/km atau biaya '
                      'kunjungan Servis Berkala '
                      '${formatRupiah(kBiayaKunjunganServisBerkala)}. '
                      'Keduanya masuk ke harga order.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _KartuPendapatan extends StatelessWidget {
  const _KartuPendapatan({required this.contoh});

  final ServicePackage contoh;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Estimasi pendapatanmu', style: text.titleMedium),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Kamu menerima 90% dari harga order, 10% biaya aplikasi.',
            style: text.bodySmall,
          ),
          const SizedBox(height: AppSpace.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: p.successTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.xxs,
              children: [
                Text(
                  '${contoh.name} ${formatRupiah(contoh.basePrice)}',
                  style: text.bodyMedium,
                ),
                Text(
                  'kamu terima ${formatRupiah(pendapatanBersih(contoh.basePrice))}',
                  style: text.titleSmall?.copyWith(color: p.success),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
