import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notifikasi lokal saat status pesanan berubah atau order baru masuk.
/// Hanya saat aplikasi terbuka / di latar; notifikasi saat aplikasi ditutup
/// butuh server push (FCM) dan sengaja tidak dipakai (desain teknis 5.5).
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _siap = false;

  static const _kanal = AndroidNotificationDetails(
    'pesanan',
    'Status pesanan',
    channelDescription: 'Perubahan status pesanan dan order masuk',
    importance: Importance.high,
    priority: Priority.high,
    color: Color(0xFFC2410C),
  );

  Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notifikasi'),
        ),
      );
      _siap = true;
    } catch (_) {
      // Notifikasi pelengkap: aplikasi tetap jalan tanpa notifikasi.
    }
  }

  /// Android 13+ meminta izin notifikasi. Dipanggil saat pertama dibutuhkan
  /// (pelanggan punya pesanan berjalan / mitra online), bukan saat aplikasi
  /// dibuka. Setelah dua kali ditolak, Android tidak menampilkannya lagi.
  Future<void> mintaIzin() async {
    if (!_siap) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  /// [id] sama untuk satu pesanan supaya notifikasi lama diganti yang baru.
  Future<void> tampilkan({
    required int id,
    required String judul,
    required String isi,
  }) async {
    if (!_siap) return;
    try {
      await _plugin.show(
        id: id,
        title: judul,
        body: isi,
        notificationDetails: const NotificationDetails(android: _kanal),
      );
    } catch (_) {}
  }
}
