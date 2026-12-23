import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'uuid.dart';

/// Aliran realtime yang menyambung ulang sendiri. `.stream()` milik Supabase
/// menutup diri untuk seterusnya begitu satu kali pemuatan datanya gagal,
/// jadi tanpa ini layar berhenti diperbarui setelah internet sempat putus.
///
/// Error tetap diteruskan (layar boleh menampilkannya); data berikutnya
/// menandakan aliran sudah pulih.
Stream<T> aliranAwet<T>(
  Stream<T> Function() buat, {
  Duration jeda = const Duration(seconds: 3),
}) {
  late final StreamController<T> keluar;
  StreamSubscription<T>? sub;
  Timer? ulang;

  void sambung() {
    sub = buat().listen(
      keluar.add,
      onError: keluar.addError,
      onDone: () => ulang = Timer(jeda, sambung),
    );
  }

  keluar = StreamController<T>(
    onListen: sambung,
    onCancel: () async {
      ulang?.cancel();
      await sub?.cancel();
    },
  );
  return keluar.stream;
}

/// Memberi tahu setiap kali [tabel] berubah, dan setelah tersambung kembali
/// (perubahan selama internet putus tidak dikirim ulang oleh server). RLS
/// menyaring supaya hanya baris yang boleh dibaca yang sampai.
Stream<void> perubahanTabel(
  SupabaseClient client,
  String tabel, {
  PostgresChangeEvent peristiwa = PostgresChangeEvent.all,
  PostgresChangeFilter? filter,
}) {
  late final StreamController<void> aliran;
  RealtimeChannel? kanal;
  var pernahTersambung = false;
  aliran = StreamController<void>(
    onListen: () {
      kanal = client
          .channel('$tabel-${uuidV4()}')
          .onPostgresChanges(
            event: peristiwa,
            schema: 'public',
            table: tabel,
            filter: filter,
            callback: (_) => aliran.add(null),
          )
          .subscribe((status, _) {
            if (status != RealtimeSubscribeStatus.subscribed) return;
            if (pernahTersambung) aliran.add(null);
            pernahTersambung = true;
          });
    },
    onCancel: () async {
      final k = kanal;
      if (k != null) await client.removeChannel(k);
    },
  );
  return aliran.stream;
}
