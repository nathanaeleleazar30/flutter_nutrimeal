import '../../core/constants/api_config.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/menu_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../../data/local/preferences/preferences_service.dart';
import '../../services/notification_service.dart';
import '../../widgets/main_top_bar.dart';
import '../address_screen.dart';
import '../bantuan_faq_screen.dart';
import '../langganan_saya_screen.dart';
import '../payment_method_screen.dart';
import '../profile_detail_screen.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onCartTap;
  final bool showBottomNav;

  const ProfileScreen({super.key, this.onCartTap, this.showBottomNav = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  bool _notificationsEnabled = true;
  bool _isUpdatingNotification = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthController>();
      auth.fetchCustomerProfile();
      context.read<NutriMealMenuController>().refreshActiveSubscription(
        auth.customerId,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadSettings();
    }
  }

  Future<void> _loadSettings() async {
    final prefEnabled = await PreferencesService.instance
        .isNotificationEnabled();
    bool osGranted = true;
    if (!kIsWeb) {
      try {
        final status = await Permission.notification.status;
        osGranted = status.isGranted || status.isProvisional;
      } catch (_) {
        // Fallback untuk platform non-mobile / unit test tanpa plugin channel
        osGranted = true;
      }
    }
    final effectiveEnabled = prefEnabled && osGranted;
    if (mounted) {
      setState(() {
        _notificationsEnabled = effectiveEnabled;
      });
    }
  }

  Future<void> _showOpenNotificationSettingsDialog() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Izin Notifikasi Diperlukan',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        content: Text(
          'Izin notifikasi ditolak secara permanen di perangkat Anda. Aktifkan izin notifikasi melalui Pengaturan agar Anda menerima info pesanan & promo.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Nanti',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await openAppSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Buka Pengaturan',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleNotificationToggle(bool targetValue) async {
    if (_isUpdatingNotification) return;
    _isUpdatingNotification = true;
    final auth = context.read<AuthController>();
    final customerId = auth.customerId;

    try {
      if (targetValue) {
        PermissionStatus osStatus = PermissionStatus.granted;
        if (!kIsWeb) {
          try {
            osStatus = await Permission.notification.request();
          } catch (_) {
            osStatus = PermissionStatus.granted;
          }
        }

        final fcmSettings = await NotificationService.instance
            .requestPermission();

        if (!mounted) return;

        if (osStatus.isPermanentlyDenied) {
          setState(() => _notificationsEnabled = false);
          await PreferencesService.instance.setNotificationEnabled(false);
          await _showOpenNotificationSettingsDialog();
          return;
        }

        final fcmDenied =
            fcmSettings != null &&
            fcmSettings.authorizationStatus == AuthorizationStatus.denied;
        if ((!osStatus.isGranted && !osStatus.isProvisional) || fcmDenied) {
          setState(() => _notificationsEnabled = false);
          await PreferencesService.instance.setNotificationEnabled(false);
          if (!mounted) return;
          CenterFeedbackToast.showError(
            context,
            message:
                'Izin notifikasi ditolak. Aktifkan izin untuk menerima info pesanan & promo.',
          );
          return;
        }

        final token = await NotificationService.instance.getFcmToken();
        await NotificationService.instance.sendTokenToBackend(
          token,
          customerId: customerId,
          enabled: true,
        );
        await PreferencesService.instance.setNotificationEnabled(true);
        if (!mounted) return;
        setState(() => _notificationsEnabled = true);
        CenterFeedbackToast.showSuccess(
          context,
          message: 'Notifikasi diaktifkan.',
        );
      } else {
        setState(() => _notificationsEnabled = false);
        await PreferencesService.instance.setNotificationEnabled(false);
        await NotificationService.instance.sendTokenToBackend(
          null,
          customerId: customerId,
          enabled: false,
        );
        if (!mounted) return;
        CenterFeedbackToast.showSuccess(
          context,
          message: 'Notifikasi dimatikan.',
        );
      }
    } finally {
      _isUpdatingNotification = false;
    }
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Konfirmasi Keluar',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun NutriMeal?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final nav = Navigator.of(context);
              Navigator.pop(ctx);
              context.read<NutriMealMenuController>().resetAllUserData();
              await context.read<AuthController>().logout();
              if (mounted) {
                nav.pushNamedAndRemoveUntil('/login', (route) => false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Keluar',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar with brand logo, notification bell, & cart badge
            MainTopBar(
              onCartTap:
                  widget.onCartTap ??
                  () => Navigator.pushNamed(context, '/cart'),
              onProfileTap: () {},
            ),

            // Profile Body Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),

                    // 1. Avatar & Profile Header (Matching Image 3)
                    _buildUserHeader(),
                    const SizedBox(height: 18),

                    // 2. White Card Container for Account Menus
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // SECTION: AKUN
                          _buildSectionLabel('AKUN'),
                          const SizedBox(height: 8),
                          _buildMenuItemRow(
                            icon: Icons.person_rounded,
                            iconColor: const Color(0xFF64748B),
                            iconBg: const Color(0xFFF1F5F9),
                            title: 'Informasi Pribadi',
                            subtitle: 'Ubah nama, email, no. telp',
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ProfileDetailScreen(),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 20, color: Color(0xFFF1F5F9)),
                          _buildMenuItemRow(
                            icon: Icons.location_on_rounded,
                            iconColor: const Color(0xFF64748B),
                            iconBg: const Color(0xFFF1F5F9),
                            title: 'Alamat Pengiriman',
                            subtitle: 'Atur alamat kantor & rumah',
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AddressScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // SECTION: TRANSAKSI
                          _buildSectionLabel('TRANSAKSI'),
                          const SizedBox(height: 8),
                          _buildMenuItemRow(
                            icon: Icons.receipt_long_rounded,
                            iconColor: const Color(0xFF64748B),
                            iconBg: const Color(0xFFF1F5F9),
                            title: 'Riwayat Pesanan',
                            subtitle: 'Lacak status & riwayat order Anda',
                            onTap: () {
                              Navigator.pushNamed(context, '/riwayat-pesanan');
                            },
                          ),
                          const Divider(height: 20, color: Color(0xFFF1F5F9)),
                          _buildMenuItemRow(
                            icon: Icons.account_balance_wallet_rounded,
                            iconColor: const Color(0xFF64748B),
                            iconBg: const Color(0xFFF1F5F9),
                            title: 'Metode Pembayaran',
                            subtitle: 'Kartu, e-wallet terhubung',
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PaymentMethodScreen(
                                    showBottomBar: false,
                                  ),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 20, color: Color(0xFFF1F5F9)),
                          _buildHighlightedSubscriptionCard(),
                          const SizedBox(height: 16),

                          // SECTION: LAINNYA
                          _buildSectionLabel('LAINNYA'),
                          const SizedBox(height: 8),
                          _buildNotificationSwitchRow(),
                          const Divider(height: 20, color: Color(0xFFF1F5F9)),
                          _buildMenuItemRow(
                            icon: Icons.help_outline_rounded,
                            iconColor: const Color(0xFF64748B),
                            iconBg: const Color(0xFFF1F5F9),
                            title: 'Bantuan',
                            subtitle: 'FAQ & hubungi CS',
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const BantuanFaqScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3. Logout Button (Light Grey Pill Container with Red Icon & Text)
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _handleLogout,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF1F5F9),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.logout_rounded,
                              color: Color(0xFFDC2626),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Keluar',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 4. App Version Text
                    Text(
                      'Versi Aplikasi 2.1.0',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: const Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserHeader() {
    final auth = context.watch<AuthController>();
    final displayName = auth.currentUserName?.isNotEmpty == true
        ? auth.currentUserName!
        : (auth.currentUserEmail?.isNotEmpty == true
              ? auth.currentUserEmail!.split('@').first
              : 'Pelanggan NutriMeal');
    final displayEmail = auth.currentUserEmail?.isNotEmpty == true
        ? auth.currentUserEmail!
        : 'Belum terdaftar';
    final avatarUrl = auth.customerAvatarUrl;

    return Column(
      children: [
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileDetailScreen()),
            ).then((_) {
              if (mounted) {
                context.read<AuthController>().fetchCustomerProfile();
              }
            });
          },
          child: SizedBox(
            width: 104,
            height: 104,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                // Pure white circular frame + circular avatar (no shadow)
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: ClipOval(
                    child: Container(
                      color: const Color(0xFFF1F5F9),
                      child: (avatarUrl != null && avatarUrl.trim().isNotEmpty)
                          ? Image.network(
                              ApiConfig.resolveImageUrl(avatarUrl),
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                              width: double.infinity,
                              height: double.infinity,
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return Container(
                                  color: const Color(0xFFDCFCE7),
                                  alignment: Alignment.center,
                                  child: const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF0F8A50),
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                    color: const Color(0xFFDCFCE7),
                                    alignment: Alignment.center,
                                    child: (displayName.trim().isNotEmpty)
                                        ? Text(
                                            displayName.trim()[0].toUpperCase(),
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 34,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF0F8A50),
                                            ),
                                          )
                                        : const Icon(
                                            Icons.person,
                                            color: AppColors.primaryGreen,
                                            size: 42,
                                          ),
                                  ),
                            )
                          : Container(
                              color: const Color(0xFFDCFCE7),
                              alignment: Alignment.center,
                              child: (displayName.trim().isNotEmpty)
                                  ? Text(
                                      displayName.trim()[0].toUpperCase(),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF0F8A50),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person,
                                      color: AppColors.primaryGreen,
                                      size: 42,
                                    ),
                            ),
                    ),
                  ),
                ),
                // 3. Green Edit Pencil Button neatly anchored at bottom-right
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.edit_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // User Name
        Text(
          displayName,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 3),

        // Subtitle Email
        Text(
          displayEmail,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: const Color(0xFF64748B),
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _buildMenuItemRow({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHighlightedSubscriptionCard() {
    final menuController = context.watch<NutriMealMenuController>();
    final activeSub = menuController.activeSubscription;
    final hasSub = activeSub != null;
    final statusStr = (activeSub?['status'] ?? '').toString();
    final isPaused = statusStr == 'Dijeda';
    final pkgName =
        (activeSub?['package_name'] ?? 'Paket Langganan').toString();

    final badgeBg = isPaused
        ? const Color(0xFFFEF3C7)
        : const Color(0xFFDCFCE7);
    final badgeFg = isPaused
        ? const Color(0xFFB45309)
        : const Color(0xFF15803D);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LanggananSayaScreen()),
        ).then((_) {
          if (!mounted) return;
          final auth = context.read<AuthController>();
          context.read<NutriMealMenuController>().refreshActiveSubscription(
            auth.customerId,
          );
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: hasSub ? badgeBg : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                hasSub ? Icons.verified_rounded : Icons.calendar_month_rounded,
                color: hasSub ? badgeFg : const Color(0xFF64748B),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Langganan Saya',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      if (hasSub) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPaused ? 'Dijeda' : 'Aktif',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    hasSub ? pkgName : 'Belum ada paket langganan aktif',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: hasSub ? FontWeight.w600 : FontWeight.w400,
                      color: hasSub ? badgeFg : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: hasSub ? badgeFg : const Color(0xFF94A3B8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationSwitchRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: Color(0xFF64748B),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notifikasi',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Promo & update pesanan',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 0.85,
            child: Switch(
              value: _notificationsEnabled,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF0F8A50),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFCBD5E1),
              onChanged: _isUpdatingNotification
                  ? null
                  : (val) => _handleNotificationToggle(val),
            ),
          ),
        ],
      ),
    );
  }
}
