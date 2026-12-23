import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/env.dart';
import 'core/theme.dart';
import 'models/profile.dart';
import 'providers/auth_provider.dart';
import 'providers/data_pribadi_provider.dart';
import 'providers/favorit_provider.dart';
import 'providers/kabar_chat_provider.dart';
import 'providers/koneksi_provider.dart';
import 'providers/lokasi_provider.dart';
import 'providers/onboarding_provider.dart';
import 'providers/pendaftaran_provider.dart';
import 'providers/pesanan_aktif_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/tiket_dealer_provider.dart';
import 'screens/shared/auth_gate.dart';
import 'screens/shared/setup_supabase_screen.dart';
import 'services/auth_service.dart';
import 'services/bagikan_service.dart';
import 'services/catalog_service.dart';
import 'services/chat_service.dart';
import 'services/data_pribadi_service.dart';
import 'services/dealer_service.dart';
import 'services/favorit_service.dart';
import 'services/location_service.dart';
import 'services/mitra_service.dart';
import 'services/notification_service.dart';
import 'services/order_service.dart';
import 'services/pendaftaran_service.dart';
import 'services/profile_service.dart';
import 'services/sesi_terenkripsi.dart';
import 'services/vehicle_service.dart';
import 'widgets/banner_koneksi.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Supabase hanya diinisialisasi bila kuncinya diisi lewat env.json.
  // Tanpa kunci, aplikasi menampilkan petunjuk setup (bukan crash).
  ProfileService? profil;
  AuthProvider? auth;
  Layanan? layanan;
  if (Env.isSupabaseConfigured) {
    // Kunci "anon" lama maupun "publishable" baru dari dashboard sama-sama bisa dipakai.
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SesiTerenkripsi(prefs, supabaseUrl: Env.supabaseUrl),
      ),
    );
    final client = Supabase.instance.client;
    profil = ProfileService(client);
    auth = AuthProvider(AuthService(client), profil);
    final notifikasi = NotificationService();
    await notifikasi.init();
    layanan = Layanan(
      katalog: CatalogService(client),
      kendaraan: VehicleService(client),
      pesanan: OrderService(client),
      mitra: MitraService(client),
      chat: ChatService(client),
      pendaftaran: PendaftaranService(client),
      dealer: DealerService(client),
      favorit: FavoritService(client),
      dataPribadi: DataPribadiService(client),
      notifikasi: notifikasi,
    );
  }

  runApp(
    MontirGoApp(
      prefs: prefs,
      auth: auth,
      profil: profil,
      layanan: layanan,
      cekKoneksi: () => cekServer(Uri.parse(Env.supabaseUrl)),
    ),
  );
}

/// Service data pesanan yang dipakai alur pelanggan & mitra.
class Layanan {
  const Layanan({
    required this.katalog,
    required this.kendaraan,
    required this.pesanan,
    required this.mitra,
    required this.chat,
    required this.pendaftaran,
    required this.dealer,
    required this.favorit,
    required this.dataPribadi,
    required this.notifikasi,
  });

  final CatalogService katalog;
  final VehicleService kendaraan;
  final OrderService pesanan;
  final MitraService mitra;
  final ChatService chat;
  final PendaftaranService pendaftaran;
  final DealerService dealer;
  final FavoritService favorit;
  final DataPribadiService dataPribadi;
  final NotificationService notifikasi;
}

class MontirGoApp extends StatelessWidget {
  const MontirGoApp({
    super.key,
    required this.prefs,
    this.auth,
    this.profil,
    this.layanan,
    this.lokasi,
    this.bagikan,
    this.cekKoneksi,
  });

  final SharedPreferences prefs;

  /// Null bila Supabase belum diatur. Di tes diisi versi palsu (fake).
  final AuthProvider? auth;
  final ProfileService? profil;
  final Layanan? layanan;

  /// Null = LocationService sungguhan (GPS). Di tes diisi versi palsu.
  final LocationService? lokasi;

  /// Null = menu Bagikan, WhatsApp, dan telepon HP sungguhan.
  final BagikanService? bagikan;

  /// Null = koneksi internet tidak diperiksa (tes).
  final Future<bool> Function()? cekKoneksi;

  @override
  Widget build(BuildContext context) {
    final auth = this.auth;
    final profil = this.profil;
    final layanan = this.layanan;
    final supabaseSiap = auth != null && profil != null && layanan != null;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
        ChangeNotifierProvider(create: (_) => OnboardingProvider(prefs)),
        ChangeNotifierProvider(create: (_) => KoneksiProvider(cekKoneksi)),
        Provider<LocationService>(create: (_) => lokasi ?? LocationService()),
        Provider<BagikanService>(create: (_) => bagikan ?? BagikanService()),
        if (supabaseSiap) ...[
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<ProfileService>.value(value: profil),
          Provider<CatalogService>.value(value: layanan.katalog),
          Provider<VehicleService>.value(value: layanan.kendaraan),
          Provider<OrderService>.value(value: layanan.pesanan),
          Provider<MitraService>.value(value: layanan.mitra),
          Provider<ChatService>.value(value: layanan.chat),
          Provider<PendaftaranService>.value(value: layanan.pendaftaran),
          Provider<DealerService>.value(value: layanan.dealer),
          Provider<NotificationService>.value(value: layanan.notifikasi),
          // Dipakai Beranda dan layar yang dibuka darinya (route lain), jadi
          // dipasang di atas MaterialApp. Beranda memuat ulang saat dibuka.
          ChangeNotifierProvider(
            create: (context) =>
                LokasiProvider(context.read<LocationService>()),
          ),
          ChangeNotifierProxyProvider<AuthProvider, PesananAktifProvider>(
            create: (_) =>
                PesananAktifProvider(layanan.pesanan, layanan.notifikasi),
            update: (_, auth, aktif) => aktif!..gantiAkun(auth.profile?.id),
          ),
          ChangeNotifierProxyProvider<AuthProvider, TiketDealerProvider>(
            create: (_) => TiketDealerProvider(layanan.dealer),
            update: (_, auth, tiket) => tiket!..gantiAkun(auth.profile?.id),
          ),
          ChangeNotifierProxyProvider<AuthProvider, FavoritProvider>(
            create: (_) => FavoritProvider(layanan.favorit),
            update: (_, auth, favorit) => favorit!..gantiAkun(auth.profile?.id),
          ),
          ChangeNotifierProxyProvider<AuthProvider, AlamatProvider>(
            create: (_) => AlamatProvider(layanan.dataPribadi),
            update: (_, auth, alamat) => alamat!..gantiAkun(auth.profile?.id),
          ),
          ChangeNotifierProxyProvider<AuthProvider, KontakDaruratProvider>(
            create: (_) => KontakDaruratProvider(layanan.dataPribadi),
            update: (_, auth, kontak) => kontak!..gantiAkun(auth.profile?.id),
          ),
          // Sejak awal (bukan lazy): notifikasi chat harus muncul walau layar
          // pesanan belum pernah dibuka. Admin tidak ikut dalam chat.
          ChangeNotifierProxyProvider<AuthProvider, KabarChatProvider>(
            lazy: false,
            create: (_) => KabarChatProvider(layanan.chat, layanan.notifikasi),
            update: (_, auth, kabar) {
              final profil = auth.profile;
              final ikutChat = profil != null && profil.role != UserRole.admin;
              return kabar!..gantiAkun(ikutChat ? profil.id : null);
            },
          ),
          ChangeNotifierProxyProvider<AuthProvider, PendaftaranProvider>(
            create: (_) => PendaftaranProvider(
              layanan.pendaftaran,
              auth,
              layanan.notifikasi,
            ),
            update: (_, auth, daftar) => daftar!..gantiAkun(auth.profile),
          ),
        ],
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, tema, _) => MaterialApp(
          title: 'MontirGo',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: tema.mode,
          // Gaya dasar status bar untuk layar tanpa AppBar. Header navy
          // (Pendapatan, Akun mitra) menimpanya dengan ikon terang.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: BannerKoneksi(child: child!),
          ),
          home: supabaseSiap ? const AuthGate() : const SetupSupabaseScreen(),
        ),
      ),
    );
  }
}
