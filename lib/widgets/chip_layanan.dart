import 'package:flutter/material.dart';

import '../models/service_package.dart';
import 'status_chip.dart';

/// Tag jenis layanan, warnanya sama di semua layar (Stitch 10 & 16):
/// Darurat merah, Servis Berkala oranye, Derek navy.
class ChipLayanan extends StatelessWidget {
  const ChipLayanan(this.jenis, {super.key});

  final ServiceType jenis;

  @override
  Widget build(BuildContext context) {
    return StatusChip(
      label: jenis.label,
      tone: switch (jenis) {
        ServiceType.emergency => ChipTone.danger,
        ServiceType.routine => ChipTone.brand,
        ServiceType.towing => ChipTone.navy,
      },
    );
  }
}
