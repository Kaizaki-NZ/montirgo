import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/colors.dart';
import '../core/theme.dart';
import '../services/order_service.dart';

/// Foto privat pada satu order (bucket order-photos). Ketuk = perbesar.
class FotoOrder extends StatefulWidget {
  const FotoOrder({super.key, required this.path, required this.label});

  final String path;

  /// Dibacakan pembaca layar.
  final String label;

  @override
  State<FotoOrder> createState() => _FotoOrderState();
}

class _FotoOrderState extends State<FotoOrder> {
  late final Future<String> _url = context.read<OrderService>().urlFoto(
    widget.path,
  );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: FutureBuilder(
          future: _url,
          builder: (context, hasil) {
            final url = hasil.data;
            if (hasil.hasError) return const FotoGagal();
            if (url == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final gambar = NetworkImage(url);
            return Semantics(
              button: true,
              label: '${widget.label}. Ketuk untuk memperbesar.',
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LayarFoto(gambar: gambar),
                  ),
                ),
                child: Image(
                  image: gambar,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const FotoGagal(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class FotoGagal extends StatelessWidget {
  const FotoGagal({super.key});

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

/// Foto satu layar penuh, bisa dicubit untuk memperbesar.
class LayarFoto extends StatelessWidget {
  const LayarFoto({super.key, required this.gambar});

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
            errorBuilder: (_, _, _) => const FotoGagal(),
          ),
        ),
      ),
    );
  }
}
