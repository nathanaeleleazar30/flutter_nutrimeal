import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'controllers/auth_controller.dart';
import 'controllers/menu_controller.dart';
import 'core/constants/app_colors.dart';
import 'screens/address_screen.dart';
import 'screens/admin_chat_screen.dart';
import 'screens/bantuan_faq_screen.dart';
import 'screens/checkout_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/jadwal_screen.dart';
import 'screens/keranjang_screen.dart';
import 'screens/langganan_katalog_screen.dart';
import 'screens/langganan_saya_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_navigation_shell.dart';
import 'screens/notifikasi_screen.dart';
import 'screens/preview_shell.dart';
import 'screens/payment_method_screen.dart';
import 'screens/payment_status_screen.dart';
import 'screens/voucher_promo_screen.dart';
import 'screens/profile_detail_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/register_screen.dart';
import 'screens/riwayat_pesanan_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/verify_email_screen.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Firebase & daftarkan background handler sebelum runApp
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('[Firebase] Inisialisasi: $e');
  }

  // Inisialisasi Notification Service (Local Notifications & FCM secara graceful)
  try {
    await NotificationService.instance.initialize();
  } catch (e) {
    debugPrint('[NotificationService] Inisialisasi: $e');
  }

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider(create: (_) => NutriMealMenuController()),
      ],
      child: const NutriMealApp(),
    ),
  );
}

class NutriMealApp extends StatelessWidget {
  const NutriMealApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      title: 'NutriMeal',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        // Bridge sementara untuk dependency pihak ketiga (mis. flutter_map) yang masih memakai legacy Theme/Localizations.
        // ignore: deprecated_member_use
        return MaterialUiCompatibilityBridge(
          child: child ?? const SizedBox.shrink(),
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.mintBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryGreen,
          primary: AppColors.primaryGreen,
          surface: Colors.white,
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),
        '/verify-email': (context) => const VerifyEmailScreen(),
        '/home': (context) => const MainNavigationShell(),
        '/ai-planner': (context) => const MainNavigationShell(initialIndex: 2),
        '/menu': (context) => const MainNavigationShell(initialIndex: 1),
        '/pesan': (context) => const AdminChatScreen(),
        '/chat-ai': (context) => const AdminChatScreen(),
        '/chat-admin': (context) => const AdminChatScreen(),
        '/jadwal': (context) => const JadwalScreen(),
        '/cart': (context) => const KeranjangScreen(),
        '/checkout': (context) => const CheckoutScreen(),
        '/payment-method': (context) => const PaymentMethodScreen(),
        '/payment-status': (context) => const PaymentStatusScreen(),
        '/voucher-promo': (context) => const VoucherPromoScreen(),
        '/address': (context) => const AddressScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/profile-detail': (context) => const ProfileDetailScreen(),
        '/notifikasi': (context) => const NotifikasiScreen(),
        '/riwayat-pesanan': (context) => const RiwayatPesananScreen(),
        '/bantuan': (context) => const BantuanFaqScreen(),
        '/langganan-saya': (context) => const LanggananSayaScreen(),
        '/langganan-katalog': (context) => const LanggananKatalogScreen(),
        '/preview': (context) => const PreviewShell(),
      },
    );
  }
}
