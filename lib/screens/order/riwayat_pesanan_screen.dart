import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import 'order_detail_screen.dart';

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
  int _selectedFilterIndex =
      0; // 0: Semua, 1: Diproses, 2: Dikirim, 3: Selesai, 4: Langganan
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

  String _formatRupiah(dynamic rawValue) =>
      formatRupiah(rawValue, withSpace: true);

  String _formatDate(dynamic rawDate) {
    if (rawDate == null) return 'Baru saja';
    final dt = DateTime.tryParse(rawDate.toString())?.toLocal();
    if (dt == null) return rawDate.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${kShortMonthsId[dt.month - 1]} ${dt.year} • $hh:$mm WIB';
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

  List<Map<String, dynamic>> get _filteredOrders {
    if (_selectedFilterIndex == 0) return _orders;
    if (_selectedFilterIndex == 4) {
      return _orders.where((o) => isSubscriptionOrder(o)).toList();
    }
    return _orders.where((o) {
      if (isSubscriptionOrder(o)) return false;
      final label = _statusStyle(o).label.toLowerCase();
      if (_selectedFilterIndex == 1) {
        return label.contains('diproses') ||
            label.contains('lunas') ||
            label.contains('menunggu');
      }
      if (_selectedFilterIndex == 2) return label.contains('dikirim');
      if (_selectedFilterIndex == 3) return label.contains('selesai');
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visibleOrders = _filteredOrders;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          if (!_isLoading && _orders.isNotEmpty) _buildFilterBar(),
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
                  : visibleOrders.isEmpty
                  ? _buildEmptyState(
                      hasActiveFilter:
                          _orders.isNotEmpty && _selectedFilterIndex != 0,
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      itemCount: visibleOrders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _buildOrderCard(visibleOrders[index]),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    const labels = ['Semua', 'Diproses', 'Dikirim', 'Selesai', 'Langganan'];
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: List.generate(labels.length, (idx) {
            final isSelected = _selectedFilterIndex == idx;
            return Padding(
              padding: EdgeInsets.only(right: idx == labels.length - 1 ? 0 : 8),
              child: GestureDetector(
                onTap: () => setState(() => _selectedFilterIndex = idx),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF0F5132)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    labels[idx],
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF475569),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 16,
        right: 16,
        bottom: 12,
      ),
      decoration: const BoxDecoration(color: Color(0xFFC3E7C4)),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 15,
                color: AppColors.textDark,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Riwayat Pesanan',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ),
          const SizedBox(width: 36),
        ],
      ),
    );
  }

  Widget _buildEmptyState({bool hasActiveFilter = false}) {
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
          hasActiveFilter
              ? 'Belum ada transaksi di kategori ini'
              : (_errorMessage ?? 'Belum ada riwayat pesanan'),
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
    final isSubscription = isSubscriptionOrder(order);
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

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrderDetailScreen(order: order)),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSubscription ? const Color(0xFFF0FDF4) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSubscription
                  ? const Color(0xFFBBF7D0)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Type Kicker & Status Row
              Row(
                children: [
                  Icon(
                    isSubscription
                        ? Icons.calendar_month_rounded
                        : Icons.lunch_dining_rounded,
                    size: 14,
                    color: isSubscription
                        ? const Color(0xFF0F5132)
                        : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isSubscription ? 'LANGGANAN' : 'PESANAN MENU',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: isSubscription
                          ? const Color(0xFF0F5132)
                          : const Color(0xFF64748B),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: statusStyle.bg,
                      borderRadius: BorderRadius.circular(8),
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
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      code,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  Text(
                    _formatDate(order['created_at']),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Divider(
                height: 20,
                color: isSubscription
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFF1F5F9),
              ),
              Text(
                itemsSummary,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: isSubscription ? 14 : 13,
                  fontWeight:
                      isSubscription ? FontWeight.w800 : FontWeight.w600,
                  color: AppColors.textDark,
                  height: 1.4,
                ),
              ),
              if (schedule.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      isSubscription
                          ? Icons.event_repeat_rounded
                          : Icons.schedule_rounded,
                      size: 14,
                      color: const Color(0xFF0F8A50),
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
              Divider(
                height: 22,
                color: isSubscription
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFF1F5F9),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        isSubscription ? 'Total Paket' : 'Total Pembayaran',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _formatRupiah(total),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F8A50),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Text(
                        'Detail',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: Color(0xFF64748B),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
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
