import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/menu_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../../data/models/checkout_slot.dart';
import '../../data/models/qris_payment.dart';
import '../../services/api_service.dart';
import '../../widgets/delivery_slot_selector.dart';
import '../address_screen.dart';
import '../admin_chat_screen.dart';
import '../checkout_screen.dart';
import '../payment_method_screen.dart';
import '../voucher_promo_screen.dart';

class KeranjangScreen extends StatefulWidget {
  const KeranjangScreen({super.key});

  @override
  State<KeranjangScreen> createState() => _KeranjangScreenState();
}

class _KeranjangScreenState extends State<KeranjangScreen> {
  int _selectedAddressIndex = 0;
  CheckoutSlotsResponse _checkoutSlots =
      CheckoutSlotsResponse.fallbackFromWibNow();
  bool _isLoadingSlots = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final auth = context.read<AuthController>();
      final token = auth.authToken;
      final menu = context.read<NutriMealMenuController>();
      menu.syncSelectedDeliverySlot(_checkoutSlots);
      menu.refreshActivePendingPayment(token);
      menu.fetchMenusFromApi();
      _loadCheckoutSlots();
      await menu.syncAddressesFromBackend(auth.customerId, authToken: token);
      if (menu.deliveryAddress.fullAddress.isNotEmpty &&
          !menu.deliveryAddress.fullAddress.contains('Belum ada alamat') &&
          (menu.deliveryAddress.latitude == null ||
              menu.deliveryAddress.longitude == null)) {
        await menu.ensureAddressHasCoordinates(
          menu.deliveryAddress,
          customerId: auth.customerId,
          authToken: token,
        );
      }
    });
  }

  Future<void> _loadCheckoutSlots() async {
    if (_isLoadingSlots) return;
    setState(() => _isLoadingSlots = true);
    try {
      final token = context.read<AuthController>().authToken;
      final slots = await ApiService.instance.fetchCheckoutSlots(
        authToken: token,
      );
      if (!mounted) return;
      context.read<NutriMealMenuController>().syncSelectedDeliverySlot(slots);
      setState(() {
        _checkoutSlots = slots;
        _isLoadingSlots = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingSlots = false);
      }
    }
  }

  String _formatRupiah(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  // -------------------------------------------------------------
  // MODAL: PILIH ALAMAT PENGIRIMAN
  // -------------------------------------------------------------
  void _showSelectAddressBottomSheet() {
    final controller = context.read<NutriMealMenuController>();
    final savedAddresses = controller.savedAddresses;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppColors.textDark,
                              size: 22,
                            ),
                            onPressed: () => Navigator.pop(ctx),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Pilih Alamat Pengiriman',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'NutriMeal',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF166534),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Section Title
                  Text(
                    'ALAMAT TERSIMPAN (${savedAddresses.length})',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF64748B),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Address List
                  Expanded(
                    child: savedAddresses.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.location_off_outlined,
                                    size: 40,
                                    color: Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Belum Ada Alamat Tersimpan',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Silakan tambahkan alamat pengiriman terlebih dahulu.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            child: Column(
                              children: [
                                ...List.generate(savedAddresses.length, (
                                  index,
                                ) {
                                  final addr = savedAddresses[index];
                                  final isSelected =
                                      _selectedAddressIndex == index;

                                  return GestureDetector(
                                    onTap: () {
                                      setModalState(
                                        () => _selectedAddressIndex = index,
                                      );
                                      setState(
                                        () => _selectedAddressIndex = index,
                                      );
                                    },
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isSelected
                                              ? const Color(0xFF22C55E)
                                              : const Color(0xFFE2E8F0),
                                          width: isSelected ? 1.8 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            margin: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isSelected
                                                    ? const Color(0xFF16A34A)
                                                    : const Color(0xFFCBD5E1),
                                                width: isSelected ? 6 : 2,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      '${addr.label} • ${addr.recipientName}',
                                                      style:
                                                          GoogleFonts.plusJakartaSans(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: AppColors
                                                                .textDark,
                                                          ),
                                                    ),
                                                    GestureDetector(
                                                      onTap: () {
                                                        Navigator.pop(ctx);
                                                        Navigator.push(
                                                          context,
                                                          MaterialPageRoute(
                                                            builder: (_) =>
                                                                const AddressScreen(),
                                                          ),
                                                        );
                                                      },
                                                      child: Text(
                                                        'Ubah',
                                                        style:
                                                            GoogleFonts.plusJakartaSans(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color:
                                                                  const Color(
                                                                    0xFF16A34A,
                                                                  ),
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  addr.phoneNumber,
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        fontSize: 11.5,
                                                        color: const Color(
                                                          0xFF64748B,
                                                        ),
                                                      ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  addr.fullAddress,
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                        fontSize: 11.5,
                                                        color: const Color(
                                                          0xFF475569,
                                                        ),
                                                      ),
                                                ),
                                                if (addr
                                                    .deliveryNote
                                                    .isNotEmpty) ...[
                                                  const SizedBox(height: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 4,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFF0FDF4,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      addr.deliveryNote,
                                                      style:
                                                          GoogleFonts.plusJakartaSans(
                                                            fontSize: 10.5,
                                                            color: const Color(
                                                              0xFF166534,
                                                            ),
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                                const SizedBox(height: 10),

                                // Tambah Alamat Baru Button
                                SizedBox(
                                  width: double.infinity,
                                  height: 46,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const AddressScreen(),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      color: Color(0xFF16A34A),
                                      size: 18,
                                    ),
                                    label: Text(
                                      'Tambah Alamat Baru',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF16A34A),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: Color(0xFF86EFAC),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ),
                          ),
                  ),

                  // Bottom Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        if (savedAddresses.isEmpty) {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AddressScreen(),
                            ),
                          );
                          return;
                        }
                        if (_selectedAddressIndex < savedAddresses.length) {
                          controller.selectDeliveryAddress(
                            savedAddresses[_selectedAddressIndex],
                          );
                        }
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            savedAddresses.isEmpty
                                ? 'Tambah Alamat Sekarang'
                                : 'Gunakan Alamat Ini',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            savedAddresses.isEmpty
                                ? Icons.add_rounded
                                : Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // -------------------------------------------------------------
  // MAIN BUILD
  // -------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final menuController = context.watch<NutriMealMenuController>();
    final cartItems = menuController.cartItems;
    final isCartEmpty = cartItems.isEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Top Header (Soft mint tint matching screenshot 1)
            _buildHeader(),

            if (menuController.activePendingPayment != null &&
                menuController.activePendingPayment!.isPending)
              _buildPendingQrisBanner(
                menuController,
                menuController.activePendingPayment!,
              ),

            // Content
            Expanded(
              child: isCartEmpty
                  ? _buildEmptyState()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Alamat Pengantaran Card (Image 1 top card)
                          _buildAddressCard(menuController.deliveryAddress),
                          const SizedBox(height: 14),

                          if (menuController.hasUnavailableCartItems) ...[
                            _buildUnavailableItemsBanner(menuController),
                            const SizedBox(height: 14),
                          ],

                          // 2. Items List (Cheesy Chicken & Chicken Kare)
                          ...cartItems.map(
                            (cartItem) => _buildCartItemCard(cartItem),
                          ),
                          const SizedBox(height: 10),

                          // 3. Voucher Promo Banner
                          _buildVoucherBanner(menuController),
                          const SizedBox(height: 14),

                          // 4. Pilihan Sesi Pengiriman (Makan Siang / Makan Malam)
                          DeliverySlotSelector(
                            slotsResponse: _checkoutSlots,
                            selectedBatch: menuController.selectedDeliveryBatch,
                            isLoading: _isLoadingSlots,
                            onRefresh: _loadCheckoutSlots,
                            onSelectSlot: (slot) {
                              menuController.selectDeliverySlot(
                                batch: slot.batch,
                                schedule: slot.deliverySchedule,
                              );
                            },
                            onTapClosedSlot: (slot) {
                              CenterFeedbackToast.showError(
                                context,
                                message:
                                    slot.statusMessage ??
                                    'Sesi ${slot.title} (${slot.batch}) sedang tutup. Jam batas checkout: ${slot.cutoffWindow}.',
                              );
                            },
                          ),
                          const SizedBox(height: 14),

                          // 5. Metode Pembayaran Card (QRIS matching screenshot 1)
                          _buildPaymentMethodCard(menuController),
                          const SizedBox(height: 16),

                          // 5. Ringkasan Biaya
                          _buildPriceSummary(menuController),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
            ),

            // Sticky Bottom Checkout Bar (Total + Button)
            if (!isCartEmpty) _buildBottomCheckoutBar(menuController),
          ],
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // White circular back button
          GestureDetector(
            onTap: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.pushReplacementNamed(context, '/home');
              }
            },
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

          // Title
          Text(
            'Keranjang Saya',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),

          // White chat bubble icon matching screenshot 1
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminChatScreen()),
              );
            },
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              child: const Icon(
                Icons.chat_bubble_rounded,
                size: 24,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressCard(DeliveryAddress address) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
          // Top Row: Pin icon + Title + Ubah link
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFF16A34A),
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ALAMAT PENGANTARAN',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF94A3B8),
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      address.id.isNotEmpty
                          ? '${address.label} • ${address.recipientName}'
                          : 'Belum Ada Alamat Pengiriman',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _showSelectAddressBottomSheet,
                child: Text(
                  address.id.isNotEmpty ? 'Ubah' : 'Atur Alamat',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF16A34A),
                  ),
                ),
              ),
            ],
          ),
          if (address.phoneNumber.isNotEmpty) ...[
            const SizedBox(height: 10),
            // Phone
            Row(
              children: [
                const Icon(
                  Icons.phone_outlined,
                  size: 13,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                Text(
                  address.phoneNumber,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),

          // Full Address
          Text(
            address.fullAddress,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: const Color(0xFF64748B),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),

          // Note banner (bordered box with amber exclamation icon)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFF59E0B),
                  size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Catatan: ${address.deliveryNote}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItemCard(CartItem cartItem) {
    final controller = context.read<NutriMealMenuController>();
    final isAvailable = cartItem.item.canOrderNow;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: isAvailable
            ? null
            : Border.all(color: const Color(0xFFFECACA), width: 1.2),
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
            children: [
              // Meal Image Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  cartItem.item.imageUrl,
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 72,
                    height: 72,
                    color: const Color(0xFFDCFCE7),
                    child: const Icon(
                      Icons.restaurant_rounded,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Name, Description & Price
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cartItem.item.name,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      cartItem.item.description,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _formatRupiah(cartItem.item.price),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),

          // Stepper Pill (- 1 +)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                // Minus
                GestureDetector(
                  onTap: () => controller.decrementCartItem(cartItem.item.id),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.remove_rounded,
                      size: 14,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${cartItem.quantity}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                // Plus (solid green circle)
                GestureDetector(
                  onTap: () => controller.incrementCartItem(cartItem.item.id),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.add_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      if (!isAvailable) ...[
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.block_rounded,
                size: 15,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Tidak dapat di-checkout saat ini • Tersedia: ${cartItem.item.nextAvailableDisplay}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF991B1B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => controller.removeCartItem(cartItem.item.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Text(
                    'Hapus',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
        ],
      ),
    );
  }

  Widget _buildVoucherBanner(NutriMealMenuController controller) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const VoucherPromoScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.confirmation_number_outlined,
                color: Color(0xFF16A34A),
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                controller.voucherCode != null
                    ? 'Voucher aktif: ${controller.voucherCode}'
                    : 'Ada kode voucher atau promo?',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF334155),
                ),
              ),
            ),
            Row(
              children: [
                if (controller.voucherCode != null) ...[
                  GestureDetector(
                    onTap: () {
                      controller.removeVoucher();
                      CenterFeedbackToast.showInfo(
                        context,
                        message: 'Pemakaian voucher dibatalkan.',
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        'Batal',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  controller.voucherCode != null ? 'Ubah' : 'Gunakan',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF16A34A),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF16A34A),
                  size: 18,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodCard(NutriMealMenuController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
          // Header row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.credit_card_rounded,
                    color: Color(0xFF16A34A),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'METODE PEMBAYARAN',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF334155),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PaymentMethodScreen(),
                    ),
                  );
                },
                child: Text(
                  'Ganti',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF16A34A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Selected Payment Detail Box (QRIS terpilih)
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PaymentMethodScreen()),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
              ),
              child: Row(
                children: [
                  // QRIS Logo box
                  Container(
                    width: 62,
                    height: 28,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF86EFAC)),
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            color: Colors.black,
                            child: const Center(
                              child: Icon(
                                Icons.qr_code,
                                color: Colors.white,
                                size: 8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'QRIS',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Colors.black,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.selectedPaymentOption.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Dipilih • Pembayaran instan otomatis',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF16A34A),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingQrisBanner(
    NutriMealMenuController menuController,
    QrisPayment payment,
  ) {
    final currentSig = menuController.computeCartSignature();
    final cartChanged =
        menuController.cartItems.isNotEmpty &&
        payment.cartSignature != null &&
        payment.cartSignature!.isNotEmpty &&
        payment.cartSignature != currentSig;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cartChanged ? const Color(0xFFFFF7ED) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cartChanged
              ? const Color(0xFFFDBA74)
              : const Color(0xFFFDE68A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.qr_code_2_rounded,
                color: Color(0xFFD97706),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Menunggu pembayaran QRIS (${_formatRupiah(payment.amount)})',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          if (cartChanged) ...[
            const SizedBox(height: 6),
            Text(
              'Isi keranjang berubah. Batalkan QRIS lama terlebih dahulu jika ingin membuat QRIS dengan isi keranjang baru.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF9A3412),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CheckoutScreen(existingPayment: payment),
                  ),
                );
                if (mounted) {
                  final token = context.read<AuthController>().authToken;
                  context
                      .read<NutriMealMenuController>()
                      .refreshActivePendingPayment(token);
                }
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: Text(
                'Lanjutkan Pembayaran',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF0F8A50),
                side: const BorderSide(color: Color(0xFF0F8A50)),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceSummary(NutriMealMenuController controller) {
    final subtotal = controller.subtotal;
    final shipping = controller.shippingFee;
    final distanceKm = controller.deliveryDistanceKm;
    final shippingDiscount = controller.shippingVoucherDiscount;
    final menuDiscount = controller.menuVoucherDiscount;
    final shippingCode = controller.shippingVoucherCode;
    final menuCode = controller.menuVoucherCode;
    final hasShippingPromo = shippingDiscount > 0;
    final isFreeShipping = hasShippingPromo && shippingDiscount >= shipping;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSummaryRow('Total Menu', _formatRupiah(subtotal)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          distanceKm != null
                              ? 'Ongkos Kirim (${distanceKm.toStringAsFixed(1)} km)'
                              : 'Ongkos Kirim',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                        if (hasShippingPromo) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isFreeShipping ? 'Gratis Ongkir' : 'Promo Ongkir',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                _formatRupiah(shipping),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          if (shippingDiscount > 0) ...[
            const SizedBox(height: 10),
            _buildSummaryRow(
              shippingCode != null && shippingCode.isNotEmpty
                  ? 'Diskon Ongkir ($shippingCode)'
                  : 'Diskon Ongkir',
              '- ${_formatRupiah(shippingDiscount)}',
              valueColor: const Color(0xFF16A34A),
            ),
          ],
          if (menuDiscount > 0) ...[
            const SizedBox(height: 10),
            _buildSummaryRow(
              menuCode != null && menuCode.isNotEmpty
                  ? 'Diskon Menu ($menuCode)'
                  : 'Diskon Menu',
              '- ${_formatRupiah(menuDiscount)}',
              valueColor: const Color(0xFF16A34A),
            ),
          ],
          if (controller.voucherDiscount > 0 &&
              shippingDiscount == 0 &&
              menuDiscount == 0) ...[
            const SizedBox(height: 10),
            _buildSummaryRow(
              'Diskon Voucher',
              '- ${_formatRupiah(controller.voucherDiscount)}',
              valueColor: const Color(0xFF16A34A),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnavailableItemsBanner(NutriMealMenuController controller) {
    final unavailable = controller.unavailableCartItems;
    if (unavailable.isEmpty) return const SizedBox.shrink();
    final names = unavailable.map((c) => c.item.name).join(', ');
    final first = unavailable.first.item;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCA5A5), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Checkout Belum Dapat Dilanjutkan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Menu "$names" sudah melewati jadwal atau sedang tidak tersedia (${first.nextAvailableDisplay}). Hapus menu tersebut untuk melanjutkan checkout.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFFB91C1C),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () {
                for (final item in unavailable) {
                  controller.removeCartItem(item.item.id);
                }
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 15),
              label: Text(
                'Hapus Menu yang Tutup (${unavailable.length})',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color? valueColor}) {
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
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomCheckoutBar(NutriMealMenuController controller) {
    final grandTotal = controller.grandTotal;
    final unavailableItems = controller.unavailableCartItems;
    final hasUnavailableItems = unavailableItems.isNotEmpty;
    final selectedSlot = _checkoutSlots.findByBatch(
      controller.selectedDeliveryBatch,
    );
    final isSelectedSlotOpen =
        _checkoutSlots.hasOpenSlot && (selectedSlot?.isOpen ?? false);
    final pending = controller.activePendingPayment;
    final hasMatchingPending =
        pending != null &&
        pending.isPending &&
        (pending.cartSignature == null ||
            pending.cartSignature!.isEmpty ||
            pending.cartSignature == controller.computeCartSignature());
    final canProceed =
        !hasUnavailableItems && (isSelectedSlotOpen || hasMatchingPending);

    String? disabledNotice;
    if (hasUnavailableItems) {
      final first = unavailableItems.first.item;
      disabledNotice = unavailableItems.length == 1
          ? 'Tidak bisa checkout: Menu "${first.name}" tidak tersedia (${first.nextAvailableDisplay}). Hapus menu ini dulu untuk checkout.'
          : 'Tidak bisa checkout: ${unavailableItems.length} menu di keranjang tidak tersedia (${first.nextAvailableDisplay}). Hapus menu yang tutup untuk checkout.';
    } else if (!canProceed) {
      disabledNotice =
          _checkoutSlots.message ??
          'Checkout tutup saat ini. Tersedia: Makan Siang 00:00–11:00 WIB & Makan Malam 13:00–17:00 WIB';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              Text(
                _formatRupiah(grandTotal),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          if (disabledNotice != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                disabledNotice,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: !canProceed
                  ? null
                  : () {
                final auth = context.read<AuthController>();
                final hasAddress =
                    controller.hasValidDeliveryAddress ||
                    (auth.customerAddress?.trim().isNotEmpty == true &&
                        !auth.customerAddress!.contains('Belum ada alamat'));
                final hasPhone =
                    (auth.customerPhone?.trim().isNotEmpty == true) ||
                    controller.deliveryAddress.phoneNumber.trim().isNotEmpty;

                if (!hasAddress || !hasPhone) {
                  _showSelectAddressBottomSheet();
                  CenterFeedbackToast.showError(
                    context,
                    message: !hasAddress
                        ? 'Mohon lengkapi atau pilih alamat pengiriman Anda terlebih dahulu.'
                        : 'Mohon lengkapi nomor WhatsApp untuk pengantaran katering.',
                  );
                  return;
                }

                final pending = controller.activePendingPayment;
                if (pending != null && pending.isPending) {
                  final currentSig = controller.computeCartSignature();
                  final cartChanged =
                      pending.cartSignature != null &&
                      pending.cartSignature!.isNotEmpty &&
                      pending.cartSignature != currentSig;
                  if (cartChanged) {
                    CenterFeedbackToast.showError(
                      context,
                      message:
                          'Anda masih memiliki QRIS menunggu pembayaran. Batalkan QRIS lama terlebih dahulu atau lanjutkan bayar.',
                    );
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                    );
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CheckoutScreen(existingPayment: pending),
                    ),
                  );
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                disabledBackgroundColor: const Color(0xFFCBD5E1),
                disabledForegroundColor: const Color(0xFF64748B),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    canProceed
                        ? 'Lanjut ke Pembayaran'
                        : (hasUnavailableItems
                              ? 'Checkout Tidak Tersedia'
                              : 'Checkout Sedang Tutup'),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: canProceed
                          ? Colors.white
                          : const Color(0xFF475569),
                    ),
                  ),
                  if (canProceed) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 40,
                color: Color(0xFF16A34A),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Keranjang Belanja Masih Kosong',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pilih hidangan bergizi seimbang dari menu katering sehat NutriMeal.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pushReplacementNamed(context, '/menu'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Eksplor Menu Sehat',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
