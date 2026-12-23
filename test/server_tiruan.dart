import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const idTiruan = '00000000-0000-4000-8000-000000000001';

/// Tabel, fungsi, dan enum yang dibaca langsung dari supabase/schema.sql.
class Skema {
  Skema._(this.tabel, this.fungsi, this.enumDb, this.bucket);

  /// tabel → (kolom → jenis)
  final Map<String, Map<String, String>> tabel;

  /// fungsi → (parameter → wajib diisi, jenis hasil)
  final Map<String, (Map<String, bool>, String)> fungsi;
  final Map<String, List<String>> enumDb;
  final Set<String> bucket;

  factory Skema.baca() {
    final sql = File('supabase/schema.sql')
        .readAsStringSync()
        .replaceAll('\r\n', '\n')
        .replaceAll(RegExp(r'--[^\n]*'), '');
    Iterable<RegExpMatch> cari(String pola) =>
        RegExp(pola, dotAll: true).allMatches(sql);

    return Skema._(
      {
        for (final m in cari(r'create table public\.(\w+) \(\n(.*?)\n\);'))
          m[1]!: {
            for (final k in RegExp(
              r'^  (\w+)\s+((?:public\.)?\w+(?:\[\])?)',
              multiLine: true,
            ).allMatches(m[2]!))
              if (!const {
                'primary',
                'unique',
                'check',
                'constraint',
                'foreign',
              }.contains(k[1]))
                k[1]!: k[2]!,
          },
      },
      {
        for (final m in cari(
          r'create function public\.(\w+)\((.*?)\)\s*returns (table \([^\n]+\)|table \(\n.*?\n\)|[\w.]+)',
        ))
          m[1]!: (
            {
              for (final p in m[2]!.split(',').map((p) => p.trim()))
                if (p.isNotEmpty)
                  p.split(RegExp(r'\s+')).first: !p.contains(' default '),
            },
            m[3]!,
          ),
      },
      {
        for (final m in cari(r'create type public\.(\w+)\s+as enum \((.*?)\)'))
          m[1]!: [for (final v in RegExp("'([^']+)'").allMatches(m[2]!)) v[1]!],
      },
      {for (final m in cari(r"\('([\w-]+)', '\1', (?:true|false)\)")) m[1]!},
    );
  }

  /// Contoh nilai yang jenisnya sama dengan yang dikirim PostgREST.
  Object? contoh(String jenis) {
    if (jenis.endsWith('[]')) return const <Object>[];
    final nama = jenis.replaceFirst('public.', '');
    if (enumDb[nama] case final nilai?) return nilai.first;
    return switch (nama) {
      'uuid' => idTiruan,
      'integer' || 'smallint' || 'bigint' => 1,
      'numeric' || 'double' || 'real' => 1.5,
      'boolean' => true,
      'timestamptz' => '2026-12-24T03:00:00+00:00',
      'date' => '2026-12-24',
      'jsonb' => const <String, Object?>{},
      _ => 'teks',
    };
  }
}

/// Server Supabase tiruan. Setiap permintaan dicocokkan dengan schema.sql:
/// nama tabel, kolom, fungsi, dan parameter yang salah tercatat di [masalah].
/// Jawabannya dibentuk dari skema yang sama, dan hanya berisi kolom yang diminta.
class ServerTiruan {
  final skema = Skema.baca();
  final masalah = <String>[];
  final permintaan = <http.Request>[];

  /// Nilai khusus untuk kolom yang isinya tidak bebas: 'tabel.kolom' → nilai.
  final isi = <String, Object?>{};

  /// Jawaban khusus per fungsi atau 'tabel:METODE'.
  final jawaban = <String, Object? Function(http.Request)>{};

  late final client = SupabaseClient(
    'http://localhost',
    'kunci-anon',
    httpClient: MockClient(_jawab),
    authOptions: const AuthClientOptions(
      autoRefreshToken: false,
      authFlowType: AuthFlowType.implicit,
    ),
  );

  Future<void> masuk() => client.auth.signInWithPassword(
    email: 'rina@montirgo.test',
    password: 'rahasia123',
  );

  http.Request terakhir(String akhiran) =>
      permintaan.lastWhere((r) => r.url.path.endsWith(akhiran));

  static Map<String, dynamic> badan(http.Request r) =>
      jsonDecode(r.body) as Map<String, dynamic>;

  Future<http.Response> _jawab(http.Request r) async {
    permintaan.add(r);
    final bagian = r.url.pathSegments;
    return switch (bagian.first) {
      'rest' when bagian[2] == 'rpc' => _rpc(r, bagian[3]),
      'rest' => _tabel(r, bagian[2]),
      'storage' => _storage(r, bagian.skip(3).toList()),
      _ => _auth(r, bagian.last),
    };
  }

  http.Response _kirim(http.Request r, Object? isi, [int status = 200]) =>
      http.Response(
        jsonEncode(isi),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
        request: r,
      );

  // ---- Tabel ----

  http.Response _tabel(http.Request r, String tabel) {
    final kolom = skema.tabel[tabel];
    if (kolom == null) {
      masalah.add('tabel $tabel tidak ada');
      return _kirim(r, {'message': 'tabel tidak ada', 'code': 'x'}, 404);
    }
    final kueri = r.url.queryParameters;
    for (final MapEntry(key: k, value: v) in kueri.entries) {
      switch (k) {
        case 'select' || 'limit' || 'offset' || 'columns':
          break;
        case 'order' || 'on_conflict':
          for (final o in v.split(',')) {
            _cekKolom(tabel, o.split('.').first);
          }
        case _ when k.contains('.'):
          final [relasi, nama] = k.split('.');
          _cekKolom(relasi, nama);
        case _:
          _cekKolom(tabel, k);
      }
    }
    if (r.body.isNotEmpty) {
      final badan = jsonDecode(r.body);
      for (final baris in badan is List ? badan : [badan]) {
        for (final k in (baris as Map).keys) {
          _cekKolom(tabel, k as String);
        }
      }
    }
    final khusus = jawaban['$tabel:${r.method}'];
    if (khusus != null) return _kirim(r, khusus(r));
    final pilih = kueri['select'];
    if (r.method != 'GET' && pilih == null) {
      return http.Response('', 201, request: r);
    }
    final baris = _baris(tabel, pilih ?? '*');
    final satu = r.headers['Accept']?.contains('pgrst.object') ?? false;
    return _kirim(r, satu ? baris : [baris]);
  }

  void _cekKolom(String tabel, String kolom) {
    if (!(skema.tabel[tabel]?.containsKey(kolom) ?? false)) {
      masalah.add('kolom $tabel.$kolom tidak ada');
    }
  }

  /// '*, mitra:profiles!fk(full_name)' → baris contoh dengan kolom itu saja.
  Map<String, Object?> _baris(String tabel, String pilih) {
    final hasil = <String, Object?>{};
    for (final p in _pisah(pilih)) {
      final relasi = RegExp(r'^(?:(\w+):)?(\w+)(?:!\w+)*\((.*)\)$')
          .firstMatch(p);
      if (relasi != null) {
        final [alias, nama!, anak!] = relasi.groups([1, 2, 3]);
        if (!skema.tabel.containsKey(nama)) {
          masalah.add('relasi $nama tidak ada');
        }
        final baris = _baris(nama, anak);
        final banyak = const {'partner_documents', 'reviews'}.contains(nama);
        hasil[alias ?? nama] = banyak ? [baris] : baris;
      } else if (p == '*') {
        for (final k in skema.tabel[tabel]?.keys ?? const <String>[]) {
          hasil[k] = _nilai(tabel, k);
        }
      } else {
        _cekKolom(tabel, p);
        hasil[p] = _nilai(tabel, p);
      }
    }
    return hasil;
  }

  Object? _nilai(String tabel, String kolom) => isi.containsKey('$tabel.$kolom')
      ? isi['$tabel.$kolom']
      : skema.contoh(skema.tabel[tabel]?[kolom] ?? 'text');

  /// Memisah di koma yang tidak berada di dalam kurung.
  static List<String> _pisah(String teks) {
    final hasil = <String>[];
    var dalam = 0, awal = 0;
    for (var i = 0; i <= teks.length; i++) {
      final c = i < teks.length ? teks[i] : ',';
      if (c == '(') dalam++;
      if (c == ')') dalam--;
      if (c == ',' && dalam == 0) {
        hasil.add(teks.substring(awal, i).trim());
        awal = i + 1;
      }
    }
    return hasil;
  }

  // ---- Fungsi ----

  http.Response _rpc(http.Request r, String nama) {
    final fungsi = skema.fungsi[nama];
    if (fungsi == null) {
      masalah.add('fungsi $nama tidak ada');
      return _kirim(r, {'message': 'fungsi tidak ada', 'code': 'x'}, 404);
    }
    final (parameter, hasil) = fungsi;
    final dikirim =
        (r.body.isEmpty ? null : jsonDecode(r.body) as Map?) ?? const {};
    for (final k in dikirim.keys) {
      if (!parameter.containsKey(k)) {
        masalah.add('$nama: parameter $k tidak ada');
      }
    }
    for (final MapEntry(key: k, value: wajib) in parameter.entries) {
      if (wajib && !dikirim.containsKey(k)) {
        masalah.add('$nama: $k belum dikirim');
      }
    }
    final khusus = jawaban[nama];
    if (khusus != null) return _kirim(r, khusus(r));
    if (hasil == 'void') return http.Response('', 204, request: r);
    if (hasil.startsWith('table')) {
      return _kirim(r, [
        {
          for (final k in RegExp(
            r'[(,]\s*(\w+)\s+((?:public\.)?\w+(?:\[\])?)',
          ).allMatches(hasil))
            k[1]!: skema.contoh(k[2]!),
        },
      ]);
    }
    final tabel = hasil.replaceFirst('public.', '');
    return _kirim(
      r,
      skema.tabel.containsKey(tabel) ? _baris(tabel, '*') : skema.contoh(hasil),
    );
  }

  // ---- Storage & Auth ----

  http.Response _storage(http.Request r, List<String> bagian) {
    final aksi = const {'list', 'sign', 'authenticated'}.contains(bagian.first)
        ? bagian.first
        : null;
    final bucket = aksi == null ? bagian.first : bagian[1];
    if (!skema.bucket.contains(bucket)) masalah.add('bucket $bucket tidak ada');
    final khusus = jawaban['storage:$bucket:${aksi ?? r.method}'];
    if (khusus != null) return _kirim(r, khusus(r));
    return _kirim(r, switch ((aksi, r.method)) {
      ('sign', _) => {'signedURL': '/object/sign/$bucket/foto?token=t'},
      ('list', _) || (_, 'DELETE') => const <Object>[],
      _ => {'Key': bagian.join('/'), 'Id': idTiruan},
    });
  }

  http.Response _auth(http.Request r, String aksi) {
    final pengguna = {
      'id': idTiruan,
      'aud': 'authenticated',
      'email': 'rina@montirgo.test',
      'app_metadata': const <String, Object?>{},
      'user_metadata': const <String, Object?>{},
      'created_at': '2026-12-24T03:00:00Z',
    };
    final khusus = jawaban['auth:$aksi'];
    if (khusus != null) return _kirim(r, khusus(r));
    return switch (aksi) {
      'token' || 'signup' => _kirim(r, {
        'access_token': _jwt(),
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'segar',
        'user': pengguna,
      }),
      'user' => _kirim(r, pengguna),
      'logout' => http.Response('', 204, request: r),
      _ => _kirim(r, const <String, Object?>{}),
    };
  }

  static String _jwt() {
    String kode(Object isi) =>
        base64Url.encode(utf8.encode(jsonEncode(isi))).replaceAll('=', '');
    final habis = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return '${kode({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${kode({'sub': idTiruan, 'exp': habis})}.${kode('tanda')}';
  }
}
