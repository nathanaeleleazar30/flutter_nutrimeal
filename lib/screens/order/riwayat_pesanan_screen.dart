import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';

class RiwayatPesananScreen extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> Function(String customerId)?
  fetchOrdersOverride;
  final String? customerIdOverride;

  const RiwayatPesananScreen({
    super.key,
    this.fetchOrdersOverride,
    this.customerIdOverride,
  });

  @override
  State<RiwayatPesananScreen> createState() => _RiwayatPesananScreenState();
}

class _RiwayatPesananScreenState extends State<RiwayatPesananScreen>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _orders = [];
  StreamSubscription<Map<String, dynamic>>? _fcmPushSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fcmPushSub = NotificationService.instance.onForegroundPushStream.listen((
      _,
    ) {
      if (mounted) {
        _loadOrders();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadOrders();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadOrders();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fcmPushSub?.cancel();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    final auth = context.read<AuthController>();
    final customerId = (widget.customerIdOverride ?? auth.customerId ?? '')
        .trim();

    if (customerId.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _orders = [];
        _errorMessage = 'Silakan masuk untuk melihat riwayat pesanan Anda.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = widget.fetchOrdersOverride != null
          ? await widget.fetchOrdersOverride!(customerId)
          : await ApiService.instance.fetchOrders(customerId: customerId);

      list.sort((a, b) {
        final da =
            DateTime.tryParse(a['created_at']?.toString() ?? '') ??
            DateTime(2000);
        final db =
            DateTime.tryParse(b['created_at']?.toString() ?? '') ??
            DateTime(2000);
        return db.compareTo(da);
      });

      if (!mounted) return;
      setState(() {
        _orders = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat riwayat pesanan. Tarik untuk muat ulang.';
      });
    }
  }

  String _formatRupiah(dynamic rawValue) {
    final numeric = rawValue is num
        ? rawValue.round()
        : (double.tryParse(rawValue?.toString() ?? '0')?.round() ?? 0);
    final str = numeric.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final reverseIdx = str.length - i;
      buffer.write(str[i]);
      if (reverseIdx > 1 && reverseIdx % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${numeric < 0 ? '-' : ''}Rp ${buffer.toString()}';
  }

  String _formatDate(dynamic rawDate) {
    if (rawDate == null) return 'Baru saja';
    final dt = DateTime.tryParse(rawDate.toString())?.toLocal();
    if (dt == null) return rawDate.toString();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} • $hh:$mm WIB';
  }

  _OrderStatusStyle _statusStyle(Map<String, dynamic> order) {
    final paymentStatus =
        (order['payment_status'] ?? '').toString().trim().toLowerCase();
    final status = (order['status'] ?? '').toString().trim().toLowerCase();
    final combined = '$status $paymentStatus'.trim();

    if (combined.contains('selesai') || combined.contains('completed')) {
      return const _OrderStatusStyle(
        label: 'Selesai',
        bg: Color(0xFFDCFCE7),
        fg: Color(0xFF166534),
      );
    }
    if (combined.contains('dikirim') || combined.contains('shipped')) {
      return const _OrderStatusStyle(
        label: 'Dikirim',
        bg: Color(0xFFE0F2FE),
        fg: Color(0xFF0369A1),
      );
    }
    if (combined.contains('diproses') || combined.contains('processing')) {
      return const _OrderStatusStyle(
        label: 'Diproses',
        bg: Color(0xFFDCFCE7),
        fg: Color(0xFF16A34A),
      );
    }
    if (combined.contains('lunas') || combined.contains('paid')) {
      return const _OrderStatusStyle(
        label: 'Lunas',
        bg: Color(0xFFDCFCE7),
        fg: Color(0xFF15803D),
      );
    }
    if (combined.contains('batal') || combined.contains('cancel')) {
      return const _OrderStatusStyle(
        label: 'Dibatalkan',
        bg: Color(0xFFFEE2E2),
        fg: Color(0xFFB91C1C),
      );
    }
    if (combined.contains('pending') || combined.contains('menunggu')) {
      return const _OrderStatusStyle(
        label: 'Menunggu Pembayaran',
        bg: Color(0xFFFEF3C7),
        fg: Color(0xFFB45309),
      );
    }

    final raw = (order['status'] ?? order['payment_status'] ?? 'Diproses')
        .toString()
        .trim();
    return _OrderStatusStyle(
      label: raw.isEmpty ? 'Diproses' : raw,
      bg: const Color(0xFFF1F5F9),
      fg: const Color(0xFF334155),
    );
  }

  String _extractItemsSummary(Map<String, dynamic> order) {
    final items = order['items'];
    if (items is List && items.isNotEmpty) {
      final parts = <String>[];
      for (final item in items) {
        if (item is Map) {
          final name =
              (item['menu_name'] ??
                      item['name'] ??
                      item['title'] ??
                      item['package_name'] ??
                      'Menu')
                  .toString();
          final qty = item['quantity'] ?? item['qty'] ?? 1;
          parts.add('${qty}x $name');
        } else if (item != null) {
          parts.add(item.toString());
        }
      }
      if (parts.isNotEmpty) return parts.join(', ');
    }
    final fallback =
        order['package_name'] ?? order['menu_name'] ?? order['notes'];
    if (fallback != null && fallback.toString().trim().isNotEmpty) {
      return fallback.toString().trim();
    }
    return 'Pesanan Catering NutriMeal';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadOrders,
              color: const Color(0xFF15803D),
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF15803D),
                      ),
                    )
                  : _orders.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      itemCount: _orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _buildOrderCard(_orders[index]),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFA2D8B0), Color(0xFFBFE7C9)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Row(
            children: [
              Material(
                color: Colors.white,
                shape: const CircleBorder(),
                elevation: 1,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(context),
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: AppColors.textDark,
                      size: 26,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Riwayat Pesanan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      'Daftar pesanan & status pengantaran',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _loadOrders,
                tooltip: 'Muat ulang',
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 60),
        Container(
          width: 76,
          height: 76,
          decoration: const BoxDecoration(
            color: Color(0xFFDCFCE7),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.receipt_long_rounded,
            size: 38,
            color: Color(0xFF16A34A),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _errorMessage ?? 'Belum ada riwayat pesanan',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Pesanan yang kamu buat atau dicatat oleh Admin akan otomatis tampil di sini.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final code =
        (order['order_code'] ??
                order['order_number'] ??
                order['code'] ??
                '#ORD-${order['id'] ?? '-'}')
            .toString();
    final statusStyle = _statusStyle(order);
    final itemsSummary = _extractItemsSummary(order);
    final schedule =
        (order['delivery_schedule'] ??
                order['delivery_batch'] ??
                order['session'] ??
                '')
            .toString()
            .trim();
    final total =
        order['total_price'] ??
        order['total_amount'] ??
        order['total'] ??
        order['amount'] ??
        0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  code,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusStyle.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusStyle.label,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: statusStyle.fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _formatDate(order['created_at']),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              color: const Color(0xFF94A3B8),
              fontWeight: FontWeight.w500,
            ),
          ),
          const Divider(height: 20, color: Color(0xFFF1F5F9)),
          Text(
            itemsSummary,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF334155),
              height: 1.4,
            ),
          ),
          if (schedule.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: Color(0xFF16A34A),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    schedule,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Pembayaran',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                _formatRupiah(total),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF15803D),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderStatusStyle {
  final String label;
  final Color bg;
  final Color fg;

  const _OrderStatusStyle({
    required this.label,
    required this.bg,
    required this.fg,
  });
}
