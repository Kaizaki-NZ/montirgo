import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../widgets/field_label.dart';

/// Batas odometer, sama dengan aturan di database.
const kOdometerMaks = 2000000;

/// Dua isian "Servis Terakhir": km (dasar pengingat) dan tanggal (opsional).
/// Dipakai di form kendaraan (39) dan sheet "Isi Km" di Pengingat Servis (17).
class IsianServisTerakhir extends StatelessWidget {
  const IsianServisTerakhir({
    super.key,
    required this.km,
    required this.tanggal,
    required this.onTanggal,
    this.wajib = false,
  });

  final TextEditingController km;
  final DateTime? tanggal;
  final ValueChanged<DateTime?> onTanggal;

  /// Km harus diisi (sheet). Di form kendaraan boleh dikosongkan.
  final bool wajib;

  Future<void> _pilihTanggal(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final n = clock.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    final hasil = await showDatePicker(
      context: context,
      initialDate: tanggal ?? hariIni,
      firstDate: DateTime(n.year - 10),
      lastDate: hariIni,
      currentDate: hariIni,
      helpText: 'Tanggal servis terakhir',
      // Aplikasi tidak memakai locale; nama bulan di kalender ini saja.
      builder: (context, child) => Localizations.override(
        context: context,
        locale: const Locale('id'),
        delegates: GlobalMaterialLocalizations.delegates,
        child: child,
      ),
    );
    if (hasil != null) onTanggal(hasil);
  }

  String? _cekKm(String? nilai) {
    final teks = nilai?.trim() ?? '';
    if (teks.isEmpty) {
      if (wajib) return 'Isi km servis terakhir.';
      return tanggal == null ? null : 'Isi km saat servis itu.';
    }
    final angka = int.tryParse(teks);
    if (angka == null || angka > kOdometerMaks) {
      return 'Isi angka km, mis. 12450.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final t = tanggal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Kilometer saat servis terakhir', pertama: true),
        TextFormField(
          controller: km,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            hintText: 'Contoh: 11200',
            suffixText: 'km',
          ),
          validator: _cekKm,
        ),
        const FieldLabel('Tanggal servis terakhir (opsional)'),
        Semantics(
          button: true,
          child: InkWell(
            onTap: () => _pilihTanggal(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InputDecorator(
              decoration: InputDecoration(
                suffixIcon: t == null
                    ? Icon(AppIcons.calendarBlank, color: p.textSecondary)
                    : IconButton(
                        tooltip: 'Hapus tanggal',
                        onPressed: () => onTanggal(null),
                        icon: Icon(AppIcons.x, color: p.textSecondary),
                      ),
              ),
              child: Text(
                t == null ? 'Pilih tanggal' : formatTanggal(t),
                style: text.bodyLarge?.copyWith(
                  color: t == null ? p.textSecondary : null,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
