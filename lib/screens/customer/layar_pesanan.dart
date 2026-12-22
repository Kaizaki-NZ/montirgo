import 'package:flutter/material.dart';

import '../../models/order.dart';
import 'bayar_ulasan_screen.dart';
import 'darurat/mencari_montir_screen.dart';
import 'lacak_montir_screen.dart';
import 'servis/pesanan_servis_screen.dart';

/// Layar yang tepat untuk satu pesanan pelanggan sesuai jenis & statusnya.
/// Dipakai Beranda dan tab Pesanan.
Widget layarPesanan(Order o) {
  if (o.menungguJadwal) return PesananServisScreen(order: o);
  return switch (o.status) {
    OrderStatus.searching => MencariMontirScreen(order: o),
    OrderStatus.completed => BayarUlasanScreen(order: o),
    _ => LacakMontirScreen(order: o),
  };
}
