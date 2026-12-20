import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Label di atas kolom form: 13 sp semibold navy, jarak 20 di atas & 8 di bawah
/// (MASTER.md, polish 18 Des).
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.teks, {super.key, this.pertama = false});

  final String teks;

  /// Label pertama di form tidak perlu jarak atas.
  final bool pertama;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: pertama ? 0 : 20, bottom: AppSpace.xs),
      child: Text(teks, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}
