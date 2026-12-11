import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../core/constants/api_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../../widgets/nutri_meal_image.dart';

/// Mengidentifikasi apakah objek order merupakan transaksi Langganan Paket Katering.
bool isSubscriptionOrder(Map<String, dynamic> order) {
  if (order['is_subscription'] == true || order['is_subscription'] == 1) {
    return true;
  }
  final pkgId = (order['package_id'] ?? '').toString().trim();
  if (pkgId.isNotEmpty) return true;
  final typeStr = (order['order_type'] ?? order['type'] ?? '')
      .toString()
      .toLowerCase();
  if (typeStr.contains('subscription') || typeStr.contains('langganan')) {
    return true;
  }
  final pkgName = (order['package_name'] ?? '').toString().toLowerCase();
  if (pkgName.contains('paket') || pkgName.contains('langganan')) {
    return true;
  }
  final items = order['items'];
  if (items is List && items.isNotEmpty) {
    for (final it in items) {
      if (it is Map) {
        final n =
            (it['menu_name'] ?? it['name'] ?? it['package_name'] ?? '')
                .toString()
                .toLowerCase();
        if (n.contains('paket ') || n.contains('langganan')) return true;
      }
    }
  }
  return false;
}

class OrderDetailScreen extends StatelessWidget {
  final Map<String, dynamic> order;

  const OrderDetailScreen({super.key, required this.order});

  String _formatDate(dynamic rawDate) {
    if (rawDate == null) return '-';
    final dt = DateTime.tryParse(rawDate.toString())?.toLocal();
    if (dt == null) return rawDate.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day.toString().padLeft(2, '0')} ${kShortMonthsId[dt.month - 1]} ${dt.year} $hh:$mm WIB';
  }

  int _toInt(dynamic val, {int fallback = 0}) {
    if (val == null) return fallback;
    if (val is num) return val.round();
    return double.tryParse(val.toString())?.round() ?? fallback;
  }

  double? _toDouble(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString());
  }

  _OrderBannerMeta _resolveBannerMeta({required bool isSubscription}) {
    final paymentStatus = (order['payment_status'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final status = (order['status'] ?? '').toString().trim().toLowerCase();
    final combined = '$status $paymentStatus'.trim();

    if (combined.contains('batal') || combined.contains('cancel')) {
      return const _OrderBannerMeta(
        headline: 'Pesanan Dibatalkan',
        subtitle:
            'Pesanan ini telah dibatalkan dan tidak diproses lebih lanjut.',
        statusBadge: 'Dibatalkan',
        bannerColor: Color(0xFF991B1B),
        icon: Icons.cancel_outlined,
        stepIndex: -1,
      );
    }

    if (combined.contains('pending') || combined.contains('menunggu')) {
      return _OrderBannerMeta(
        headline: 'Menunggu Pembayaran',
        subtitle: isSubscription
            ? 'Selesaikan pembayaran QRIS agar paket langganan Anda segera aktif.'
            : 'Selesaikan pembayaran QRIS agar pesanan segera diproses dapur.',
        statusBadge: 'Menunggu Pembayaran',
        bannerColor: const Color(0xFF92400E),
        icon: Icons.account_balance_wallet_outlined,
        stepIndex: -1,
      );
    }

    if (isSubscription) {
      if (combined.contains('jeda') || combined.contains('pause')) {
        return const _OrderBannerMeta(
          headline: 'Langganan Dijeda',
          subtitle:
              'Pengiriman rutin dihentikan sementara. Anda dapat melanjutkannya kapan saja.',
          statusBadge: 'Dijeda',
          bannerColor: Color(0xFF92400E),
          icon: Icons.pause_circle_outline_rounded,
          stepIndex: 0,
        );
      }
      if (combined.contains('selesai') || combined.contains('completed')) {
        return const _OrderBannerMeta(
          headline: 'Paket Langganan Selesai',
          subtitle:
              'Periode langganan Anda telah selesai. Anda dapat berlangganan kembali kapan saja.',
          statusBadge: 'Selesai',
          bannerColor: Color(0xFF0F5132),
          icon: Icons.verified_outlined,
          stepIndex: 2,
        );
      }
      return const _OrderBannerMeta(
        headline: 'Paket Langganan Aktif',
        subtitle:
            'Pembayaran lunas. Pilih menu harian Anda atau kelola jadwal melalui Langganan Saya.',
        statusBadge: 'Aktif',
        bannerColor: Color(0xFF0F5132),
        icon: Icons.calendar_month_rounded,
        stepIndex: 1,
      );
    }

    if (combined.contains('selesai') || combined.contains('completed')) {
      return const _OrderBannerMeta(
        headline: 'Pesanan Selesai',
        subtitle:
            'Pesanan telah diterima dengan baik. Terima kasih sudah memesan!',
        statusBadge: 'Selesai',
        bannerColor: Color(0xFF0F5132),
        icon: Icons.verified_outlined,
        stepIndex: 2,
      );
    }
    if (combined.contains('dikirim') || combined.contains('shipped')) {
      return const _OrderBannerMeta(
        headline: 'Pesanan Sedang Dikirim',
        subtitle: 'Kurir NutriMeal sedang menuju ke alamat pengantaran Anda.',
        statusBadge: 'Dikirim',
        bannerColor: Color(0xFF0F5132),
        icon: Icons.local_shipping_outlined,
        stepIndex: 1,
      );
    }
    if (combined.contains('diproses') || combined.contains('processing')) {
      return const _OrderBannerMeta(
        headline: 'Pesanan Sedang Diproses',
        subtitle: 'Dapur NutriMeal sedang menyiapkan hidangan sehat Anda.',
        statusBadge: 'Diproses',
        bannerColor: Color(0xFF0F5132),
        icon: Icons.restaurant_outlined,
        stepIndex: 0,
      );
    }
    if (combined.contains('lunas') || combined.contains('paid')) {
      return const _OrderBannerMeta(
        headline: 'Pembayaran Diterima (Lunas)',
        subtitle: 'Pesanan telah dikonfirmasi dan akan disiapkan sesuai jadwal.',
        statusBadge: 'Lunas',
        bannerColor: Color(0xFF0F5132),
        icon: Icons.check_circle_outline_rounded,
        stepIndex: 0,
      );
    }

    final raw = (order['status'] ?? order['payment_status'] ?? 'Diproses')
        .toString()
        .trim();
    return _OrderBannerMeta(
      headline: raw.isEmpty ? 'Pesanan Diproses' : raw,
      subtitle: 'Pesanan Anda tercatat di sistem NutriMeal.',
      statusBadge: raw.isEmpty ? 'Diproses' : raw,
      bannerColor: const Color(0xFF0F5132),
      icon: Icons.receipt_long_rounded,
      stepIndex: 0,
    );
  }

  List<_OrderItemView> _extractItems() {
    final rawItems = order['items'];
    if (rawItems is List && rawItems.isNotEmpty) {
      final result = <_OrderItemView>[];
      for (final entry in rawItems) {
        if (entry is Map) {
          final qty = _toInt(entry['quantity'] ?? entry['qty'], fallback: 1);
          final unitPrice = _toInt(entry['unit_price'] ?? entry['price']);
          final lineTotal = _toInt(
            entry['line_total'] ?? entry['subtotal'],
            fallback: unitPrice * qty,
          );
          final rawImg =
              entry['image_url']?.toString() ?? entry['image']?.toString();
          result.add(
            _OrderItemView(
              name:
                  (entry['menu_name'] ??
                          entry['name'] ??
                          entry['title'] ??
                          entry['package_name'] ??
                          'Menu NutriMeal')
                      .toString(),
              variant: (entry['variant'] ?? entry['notes'] ?? '').toString(),
              qty: qty,
              unitPrice: unitPrice,
              lineTotal: lineTotal,
              imageUrl: (rawImg != null && rawImg.trim().isNotEmpty)
                  ? ApiConfig.resolveImageUrl(rawImg)
                  : null,
            ),
          );
        } else if (entry != null) {
          result.add(
            _OrderItemView(
              name: entry.toString(),
              variant: '',
              qty: 1,
              unitPrice: 0,
              lineTotal: 0,
            ),
          );
        }
      }
      if (result.isNotEmpty) return result;
    }

    final fallbackName =
        (order['package_name'] ??
                order['menu_name'] ??
                'Pesanan Catering NutriMeal')
            .toString()
            .trim();
    final total = _toInt(
      order['subtotal'] ??
          order['total_price'] ??
          order['total_amount'] ??
          order['total'] ??
          order['amount'],
    );
    return [
      _OrderItemView(
        name: fallbackName.isEmpty
            ? 'Pesanan Catering NutriMeal'
            : fallbackName,
        variant: (order['package_detail'] ??
                order['meal_slot'] ??
                order['delivery_schedule'] ??
                order['delivery_batch'] ??
                '')
            .toString(),
        qty: 1,
        unitPrice: total,
        lineTotal: total,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final isSubscription = isSubscriptionOrder(order);
    final meta = _resolveBannerMeta(isSubscription: isSubscription);
    final items = _extractItems();

    final orderCode =
        (order['order_code'] ??
                order['order_number'] ??
                order['code'] ??
                '#ORD-${order['id'] ?? '-'}')
            .toString();

    final total = _toInt(
      order['total_price'] ??
          order['total_amount'] ??
          order['total'] ??
          order['amount'],
    );
    final shippingFee = _toInt(
      order['shipping_fee'] ?? order['delivery_fee'] ?? order['ongkir'],
    );
    final discount = _toInt(order['discount'] ?? order['voucher_discount']);
    final rawSubtotal = _toInt(order['subtotal']);
    final computedItemsSum = items.fold<int>(0, (sum, it) => sum + it.lineTotal);
    final subtotal = rawSubtotal > 0
        ? rawSubtotal
        : (computedItemsSum > 0
              ? computedItemsSum
              : (total - shippingFee + discount).clamp(0, total));

    final distanceKm = _toDouble(order['distance_km'] ?? order['distanceKm']);
    final voucherCode = (order['voucher_code'] ?? '').toString().trim();
    final paymentMethod =
        (order['payment_method'] ?? 'QRIS').toString().trim();
    final schedule =
        (order['delivery_schedule'] ??
                order['delivery_batch'] ??
                order['session'] ??
                '')
            .toString()
            .trim();
    final recipientName =
        (order['recipient_name'] ??
                order['customer_name'] ??
                auth.currentUserName ??
                'Pelanggan NutriMeal')
            .toString()
            .trim();
    final phone =
        (order['phone'] ??
                order['customer_phone'] ??
                auth.customerPhone ??
                '')
            .toString()
            .trim();
    final address =
        (order['delivery_address'] ??
                order['address'] ??
                order['customer_address'] ??
                auth.customerAddress ??
                'Alamat pengiriman terdaftar')
            .toString()
            .trim();
    final notes = (order['notes'] ?? order['catatan'] ?? '').toString().trim();
    final paymentStatusRaw = (order['payment_status'] ?? '').toString().trim();
    const primaryAccent = Color(0xFF0F8A50);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textDark,
            size: 20,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          isSubscription ? 'Rincian Langganan' : 'Rincian Pesanan',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFE2E8F0)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // 1. Top Status Banner
          Container(
            color: meta.bannerColor,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meta.headline,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meta.subtitle,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.9),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Icon(meta.icon, color: Colors.white, size: 30),
              ],
            ),
          ),

          // 2. Tracking Stepper (Berbeda antara Makanan Biasa vs Langganan)
          if (meta.stepIndex >= 0)
            isSubscription
                ? _buildSubscriptionLifecycleStrip(meta.stepIndex)
                : _buildOrderStepper(meta.stepIndex),

          const SizedBox(height: 8),

          // 3. Alamat Pengiriman Card
          _buildSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: primaryAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isSubscription
                            ? 'Alamat Pengantaran Rutin'
                            : 'Alamat Pengiriman',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    if (schedule.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          schedule,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF166534),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        phone.isNotEmpty
                            ? '$recipientName  •  $phone'
                            : recipientName,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        address,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: const Color(0xFF475569),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // 4. Rincian Produk / Paket Langganan Card
          _buildSectionCard(
            child: isSubscription
                ? _buildSubscriptionPackageContent(
                    items.first,
                    meta.statusBadge,
                    schedule,
                    total,
                  )
                : _buildFoodItemsContent(items, meta.statusBadge),
          ),

          const SizedBox(height: 8),

          // 5. Rincian Pembayaran Card
          _buildSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rincian Pembayaran',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                _buildPriceRow(
                  isSubscription ? 'Harga Paket' : 'Subtotal Produk',
                  formatRupiah(subtotal, withSpace: true),
                ),
                const SizedBox(height: 8),
                _buildPriceRow(
                  isSubscription
                      ? 'Pengantaran Rutin'
                      : (distanceKm != null
                            ? 'Ongkos Kirim (${distanceKm.toStringAsFixed(1)} km)'
                            : 'Ongkos Kirim'),
                  shippingFee > 0
                      ? formatRupiah(shippingFee, withSpace: true)
                      : (isSubscription ? 'Termasuk dalam paket' : 'Gratis'),
                ),
                if (discount > 0) ...[
                  const SizedBox(height: 8),
                  _buildPriceRow(
                    voucherCode.isNotEmpty
                        ? 'Diskon ($voucherCode)'
                        : 'Diskon Voucher',
                    '-${formatRupiah(discount, withSpace: true)}',
                    valueColor: primaryAccent,
                  ),
                ],
                const SizedBox(height: 8),
                _buildPriceRow(
                  'Metode Pembayaran',
                  paymentMethod.isEmpty ? 'QRIS' : paymentMethod,
                ),
                const Divider(height: 22, color: Color(0xFFF1F5F9)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSubscription ? 'Total Pembayaran' : 'Total Pesanan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      formatRupiah(total, withSpace: true),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: primaryAccent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // 6. Informasi Pesanan / Transaksi Card
          _buildSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSubscription ? 'No. Transaksi' : 'No. Pesanan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          orderCode,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: orderCode));
                            CenterFeedbackToast.showSuccess(
                              context,
                              message: 'Nomor pesanan disalin',
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Text(
                              'Salin',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildInfoPair(
                  isSubscription ? 'Waktu Pembelian' : 'Waktu Pemesanan',
                  _formatDate(order['created_at']),
                ),
                if (paymentStatusRaw.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildInfoPair('Status Pembayaran', paymentStatusRaw),
                ],
                if (schedule.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildInfoPair(
                    isSubscription
                        ? 'Jadwal Pengantaran'
                        : 'Jadwal Pengantaran',
                    schedule,
                  ),
                ],
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildInfoPair('Catatan Pesanan', notes),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pushNamed(context, '/chat-admin');
                    },
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 17,
                    ),
                    label: Text(
                      'Hubungi Admin',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textDark,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (isSubscription) {
                        Navigator.pushNamed(context, '/langganan-saya');
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryAccent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      isSubscription ? 'Kelola Langganan' : 'Kembali',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFoodItemsContent(
    List<_OrderItemView> items,
    String statusBadge,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                size: 15,
                color: Color(0xFF15803D),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'NutriMeal Kitchen',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            Text(
              statusBadge,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F8A50),
              ),
            ),
          ],
        ),
        const Divider(height: 20, color: Color(0xFFF1F5F9)),
        ...List.generate(items.length, (idx) {
          final item = items[idx];
          return Padding(
            padding: EdgeInsets.only(bottom: idx == items.length - 1 ? 0 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 62,
                    height: 62,
                    child: item.imageUrl != null
                        ? NutriMealImage(
                            imageUrl: item.imageUrl!,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            color: const Color(0xFFF1F5F9),
                            child: const Icon(
                              Icons.restaurant_rounded,
                              color: Color(0xFF15803D),
                              size: 26,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      if (item.variant.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          item.variant,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'x${item.qty}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          if (item.lineTotal > 0)
                            Text(
                              formatRupiah(item.lineTotal, withSpace: true),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textDark,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSubscriptionPackageContent(
    _OrderItemView pkg,
    String statusBadge,
    String schedule,
    int total,
  ) {
    final detailText = pkg.variant.trim().isNotEmpty
        ? pkg.variant
        : (schedule.isNotEmpty
              ? 'Katering rutin harian • $schedule'
              : 'Katering rutin harian Senin–Jumat');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.card_membership_rounded,
                size: 15,
                color: Color(0xFF0F5132),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Paket Langganan Katering',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            Text(
              statusBadge,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F8A50),
              ),
            ),
          ],
        ),
        const Divider(height: 20, color: Color(0xFFF1F5F9)),
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFF0F8A50),
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pkg.name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detailText,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatRupiah(
                pkg.lineTotal > 0 ? pkg.lineTotal : total,
                withSpace: true,
              ),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSubscriptionLifecycleStrip(int activeStep) {
    const steps = ['Aktif', 'Berjalan', 'Selesai'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: List.generate(steps.length * 2 - 1, (idx) {
          if (idx.isOdd) {
            final lineStep = idx ~/ 2;
            final reached = activeStep > lineStep;
            return Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 18),
                color: reached
                    ? const Color(0xFF0F8A50)
                    : const Color(0xFFE2E8F0),
              ),
            );
          }
          final step = idx ~/ 2;
          final isDoneOrActive = activeStep >= step;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: isDoneOrActive
                      ? const Color(0xFF0F8A50)
                      : const Color(0xFFE2E8F0),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isDoneOrActive ? Icons.check_rounded : Icons.circle,
                  size: isDoneOrActive ? 14 : 6,
                  color: isDoneOrActive
                      ? Colors.white
                      : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                steps[step],
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: isDoneOrActive
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: isDoneOrActive
                      ? AppColors.textDark
                      : const Color(0xFF94A3B8),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildOrderStepper(int activeStep) {
    const steps = ['Diproses', 'Dikirim', 'Selesai'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: List.generate(steps.length * 2 - 1, (idx) {
          if (idx.isOdd) {
            final lineStep = idx ~/ 2;
            final reached = activeStep > lineStep;
            return Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 18),
                color: reached
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFE2E8F0),
              ),
            );
          }
          final step = idx ~/ 2;
          final isDoneOrActive = activeStep >= step;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: isDoneOrActive
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFE2E8F0),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isDoneOrActive ? Icons.check_rounded : Icons.circle,
                  size: isDoneOrActive ? 14 : 6,
                  color: isDoneOrActive
                      ? Colors.white
                      : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                steps[step],
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: isDoneOrActive
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: isDoneOrActive
                      ? AppColors.textDark
                      : const Color(0xFF94A3B8),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildSectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _buildPriceRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            color: const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoPair(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}

class _OrderBannerMeta {
  final String headline;
  final String subtitle;
  final String statusBadge;
  final Color bannerColor;
  final IconData icon;
  final int stepIndex;

  const _OrderBannerMeta({
    required this.headline,
    required this.subtitle,
    required this.statusBadge,
    required this.bannerColor,
    required this.icon,
    required this.stepIndex,
  });
}

class _OrderItemView {
  final String name;
  final String variant;
  final int qty;
  final int unitPrice;
  final int lineTotal;
  final String? imageUrl;

  const _OrderItemView({
    required this.name,
    required this.variant,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
    this.imageUrl,
  });
}
