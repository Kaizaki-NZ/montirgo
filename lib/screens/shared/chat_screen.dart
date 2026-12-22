import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/pesan.dart';
import '../../providers/chat_provider.dart';
import '../../providers/kabar_chat_provider.dart';
import '../../services/chat_service.dart';
import '../../services/order_service.dart';
import '../../widgets/ambil_foto.dart';

/// Chat per order (layar 13), dipakai pelanggan dan mitra. Dibuka dari layar
/// pesanan, jadi "Lihat Pesanan" cukup kembali.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ChatProvider(
        chat: context.read<ChatService>(),
        pesanan: context.read<OrderService>(),
        order: order,
        saya: context.read<KabarChatProvider>().akun ?? '',
      ),
      child: const _Isi(),
    );
  }
}

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final _teks = TextEditingController();
  final _gulir = ScrollController();
  late final ChatProvider _chat = context.read<ChatProvider>();
  late final KabarChatProvider _kabar = context.read<KabarChatProvider>();
  late final AppLifecycleListener _siklus;

  @override
  void initState() {
    super.initState();
    _kabar.bukaChat(_chat.order.id);
    _siklus = AppLifecycleListener(
      onResume: () => _aturTerlihat(true),
      onHide: () => _aturTerlihat(false),
    );
  }

  void _aturTerlihat(bool terlihat) {
    terlihat
        ? _kabar.bukaChat(_chat.order.id)
        : _kabar.tutupChat(_chat.order.id);
    _chat.aturTerlihat(terlihat);
  }

  @override
  void dispose() {
    _kabar.tutupChat(_chat.order.id);
    _siklus.dispose();
    _teks.dispose();
    _gulir.dispose();
    super.dispose();
  }

  void _keBawah() {
    if (_gulir.hasClients) _gulir.jumpTo(0); // daftar dibalik: 0 = terbaru
  }

  void _kirimTeks() {
    if (_teks.text.trim().isEmpty) return;
    unawaited(_chat.kirimTeks(_teks.text));
    _teks.clear();
    _keBawah();
  }

  Future<void> _kirimFoto() async {
    final foto = await ambilFoto(context);
    if (foto == null || !mounted) return;
    unawaited(_chat.kirimFoto(foto));
    _keBawah();
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final o = chat.order;
    final r = o.relasi;
    final pelanggan = chat.sayaPelanggan;
    final nama = pelanggan
        ? r.namaMitra ?? o.sebutanMitra
        : r.namaPelanggan ?? 'Pelanggan';
    final hp = pelanggan ? r.hpMitra : r.hpPelanggan;
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nama,
              style: text.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${o.serviceType.label} • ${o.judul}',
              style: text.bodySmall?.copyWith(color: p.textSecondary),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (hp != null && chat.bisaKirim)
            IconButton(
              tooltip:
                  'Telepon ${pelanggan ? o.sebutanMitra.toLowerCase() : 'pelanggan'}',
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: hp)),
              icon: const Icon(AppIcons.phone),
            ),
          const SizedBox(width: AppSpace.xs),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _StripStatus(chat: chat),
            Expanded(child: _daftar(chat, nama)),
            if (chat.galat != null) _BarisGalat(chat: chat),
            if (!chat.bisaKirim)
              _Ditutup(order: o)
            else ...[
              _BalasanCepat(
                daftar: pelanggan ? _cepatPelanggan : _cepatMitra,
                onPilih: (teks) {
                  unawaited(chat.kirimTeks(teks));
                  _keBawah();
                },
              ),
              _Input(kontrol: _teks, onKirim: _kirimTeks, onFoto: _kirimFoto),
            ],
          ],
        ),
      ),
    );
  }

  Widget _daftar(ChatProvider chat, String nama) {
    if (chat.memuat) return const Center(child: CircularProgressIndicator());
    final pesan = chat.pesan.reversed.toList();
    if (pesan.isEmpty) {
      // Gagal dimuat bukan berarti kosong; penjelasannya ada di baris galat.
      if (chat.galat != null) return const SizedBox.shrink();
      return _Kosong(nama: nama, pelanggan: chat.sayaPelanggan);
    }
    return ListView.builder(
      controller: _gulir,
      reverse: true,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.pageMargin,
        vertical: AppSpace.sm,
      ),
      itemCount: pesan.length,
      itemBuilder: (context, i) {
        final m = pesan[i];
        final sebelumnya = i + 1 < pesan.length ? pesan[i + 1] : null;
        final hariBaru =
            sebelumnya == null || !_hariSama(sebelumnya.createdAt, m.createdAt);
        return Column(
          key: ValueKey(m.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hariBaru) _PemisahHari(waktu: m.createdAt),
            _Gelembung(
              pesan: m,
              sendiri: m.senderId == chat.saya,
              onUlang: () => chat.kirimUlang(m),
            ),
          ],
        );
      },
    );
  }
}

const _cepatPelanggan = ['Saya di sini', 'Oke, ditunggu', 'Sudah sampai mana?'];
const _cepatMitra = [
  'Siap, tunggu sebentar',
  'Saya sudah dekat',
  'Boleh kirim foto kendaraannya?',
];

bool _hariSama(DateTime a, DateTime b) =>
    DateUtils.isSameDay(a.toLocal(), b.toLocal());

/// Status order di atas percakapan, ikut berubah secara realtime.
class _StripStatus extends StatelessWidget {
  const _StripStatus({required this.chat});

  final ChatProvider chat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final o = chat.order;
    final status = !o.menungguJawabanDerek
        ? o.labelStatus
        : chat.sayaPelanggan
        ? 'Montir menyarankan derek'
        : 'Menunggu persetujuan derek';
    final ikon = switch (o.status) {
      OrderStatus.completed => AppIcons.checkCircle,
      OrderStatus.cancelled => AppIcons.xCircle,
      _ => AppIcons.clockCountdown,
    };
    return Container(
      color: p.brandTint,
      padding: const EdgeInsets.only(left: AppSpace.pageMargin),
      child: Row(
        children: [
          Icon(ikon, size: 20, color: p.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              status,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: p.primary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Lihat Pesanan'),
          ),
        ],
      ),
    );
  }
}

class _Kosong extends StatelessWidget {
  const _Kosong({required this.nama, required this.pelanggan});

  final String nama;
  final bool pelanggan;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          children: [
            Icon(AppIcons.chatsCircle, size: 48, color: p.textSecondary),
            const SizedBox(height: AppSpace.sm),
            Text('Belum ada pesan', style: text.titleMedium),
            const SizedBox(height: AppSpace.xxs),
            Text(
              pelanggan
                  ? 'Beri tahu $nama patokan lokasimu, atau kirim foto '
                        'kendaraanmu.'
                  : 'Tanyakan patokan lokasi atau kondisi kendaraan ke $nama.',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _PemisahHari extends StatelessWidget {
  const _PemisahHari({required this.waktu});

  final DateTime waktu;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Text(
        _hariSama(waktu, clock.now()) ? 'Hari ini' : formatTanggal(waktu),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: p.textSecondary),
      ),
    );
  }
}

class _Gelembung extends StatelessWidget {
  const _Gelembung({
    required this.pesan,
    required this.sendiri,
    required this.onUlang,
  });

  final Pesan pesan;
  final bool sendiri;
  final VoidCallback onUlang;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final gagal = pesan.status == StatusKirim.gagal;
    final keterangan = switch (pesan.status) {
      StatusKirim.mengirim => 'Mengirim…',
      StatusKirim.gagal => 'Gagal terkirim. Ketuk untuk kirim ulang.',
      StatusKirim.terkirim when sendiri =>
        '${formatJam(pesan.createdAt)} • '
            '${pesan.dibaca ? 'Dibaca' : 'Terkirim'}',
      StatusKirim.terkirim => formatJam(pesan.createdAt),
    };
    const sudut = Radius.circular(AppRadius.lg);
    const lancip = Radius.circular(4);
    return Align(
      alignment: sendiri ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: InkWell(
          onTap: gagal ? onUlang : null,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Column(
              crossAxisAlignment: sendiri
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: sendiri ? p.primary : p.surface,
                    border: sendiri ? null : Border.all(color: p.border),
                    borderRadius: BorderRadius.only(
                      topLeft: sudut,
                      topRight: sudut,
                      bottomLeft: sendiri ? sudut : lancip,
                      bottomRight: sendiri ? lancip : sudut,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Bingkai tipis supaya foto terang tidak menyatu
                      // dengan latar layar.
                      if (pesan.adaFoto)
                        Padding(
                          padding: const EdgeInsets.all(AppSpace.xxs),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: _Foto(pesan: pesan),
                          ),
                        ),
                      if (pesan.isi != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.sm,
                            vertical: AppSpace.xs,
                          ),
                          child: Text(
                            pesan.isi!,
                            style: text.bodyLarge?.copyWith(
                              color: sendiri ? p.onPrimary : p.textPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  keterangan,
                  style: text.labelMedium?.copyWith(
                    color: gagal ? p.danger : p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto di gelembung; ketuk untuk melihat penuh dan memperbesar.
class _Foto extends StatefulWidget {
  const _Foto({required this.pesan});

  final Pesan pesan;

  @override
  State<_Foto> createState() => _FotoState();
}

class _FotoState extends State<_Foto> {
  Future<String?>? _url;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  @override
  void didUpdateWidget(_Foto lama) {
    super.didUpdateWidget(lama);
    _siapkan();
  }

  void _siapkan() {
    final path = widget.pesan.pathFoto;
    if (widget.pesan.fotoLokal != null || path == null || _url != null) return;
    _url = context
        .read<OrderService>()
        .urlFoto(path)
        .then<String?>((u) => u)
        .catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final lokal = widget.pesan.fotoLokal;
    if (lokal != null) return _bingkai(context, MemoryImage(lokal));
    return FutureBuilder(
      future: _url,
      builder: (context, hasil) {
        final url = hasil.data;
        if (url != null) return _bingkai(context, NetworkImage(url));
        return SizedBox(
          width: 220,
          height: 160,
          child: Center(
            child: hasil.connectionState == ConnectionState.done
                ? const _FotoGagal()
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }

  Widget _bingkai(BuildContext context, ImageProvider gambar) => Semantics(
    button: true,
    label: 'Foto. Ketuk untuk memperbesar.',
    child: GestureDetector(
      onTap: widget.pesan.status == StatusKirim.gagal
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _FotoPenuh(gambar: gambar),
              ),
            ),
      child: Image(
        image: gambar,
        width: 220,
        height: 160,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox(
          width: 220,
          height: 160,
          child: Center(child: _FotoGagal()),
        ),
      ),
    ),
  );
}

class _FotoGagal extends StatelessWidget {
  const _FotoGagal();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ColoredBox(
      color: p.surfaceSubtle,
      child: SizedBox.expand(
        child: Center(
          child: Text(
            'Foto belum bisa dimuat.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: p.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _FotoPenuh extends StatelessWidget {
  const _FotoPenuh({required this.gambar});

  final ImageProvider gambar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Foto')),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: Image(
            image: gambar,
            errorBuilder: (_, _, _) => const _FotoGagal(),
          ),
        ),
      ),
    );
  }
}

class _BarisGalat extends StatelessWidget {
  const _BarisGalat({required this.chat});

  final ChatProvider chat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        color: p.dangerTint,
        padding: const EdgeInsets.only(left: AppSpace.pageMargin),
        child: Row(
          children: [
            Expanded(
              child: Text(
                chat.galat!,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: p.danger),
              ),
            ),
            TextButton(
              onPressed: chat.cobaLagi,
              child: const Text('Muat Ulang'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pengganti kotak tulis setelah order berakhir atau berpindah mitra.
class _Ditutup extends StatelessWidget {
  const _Ditutup({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final sebab = switch (order.status) {
      OrderStatus.completed => 'Pesanan sudah selesai.',
      OrderStatus.cancelled => 'Pesanan dibatalkan.',
      _ => 'Pesanan tidak lagi ditangani mitra ini.',
    };
    return Container(
      width: double.infinity,
      color: p.surfaceSubtle,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Text(
        '$sebab Chat ini hanya bisa dibaca.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: p.textSecondary),
      ),
    );
  }
}

class _BalasanCepat extends StatelessWidget {
  const _BalasanCepat({required this.daftar, required this.onPilih});

  final List<String> daftar;
  final ValueChanged<String> onPilih;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageMargin),
      child: Row(
        children: [
          for (final teks in daftar) ...[
            ActionChip(
              label: Text(teks),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onPressed: () => onPilih(teks),
            ),
            const SizedBox(width: AppSpace.xs),
          ],
        ],
      ),
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.kontrol,
    required this.onKirim,
    required this.onFoto,
  });

  final TextEditingController kontrol;
  final VoidCallback onKirim;
  final VoidCallback onFoto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.xs,
        AppSpace.xxs,
        AppSpace.sm,
        AppSpace.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: 'Kirim foto',
            style: IconButton.styleFrom(
              fixedSize: const Size.square(AppSpace.touchTarget),
            ),
            onPressed: onFoto,
            icon: const Icon(AppIcons.camera),
          ),
          const SizedBox(width: AppSpace.xxs),
          Expanded(
            child: TextField(
              controller: kontrol,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(500)],
              decoration: const InputDecoration(hintText: 'Tulis pesan…'),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          ValueListenableBuilder(
            valueListenable: kontrol,
            builder: (context, nilai, _) => IconButton.filled(
              tooltip: 'Kirim pesan',
              style: IconButton.styleFrom(
                fixedSize: const Size.square(AppSpace.touchTarget),
              ),
              onPressed: nilai.text.trim().isEmpty ? null : onKirim,
              icon: const Icon(AppIconsFill.paperPlaneRight),
            ),
          ),
        ],
      ),
    );
  }
}
