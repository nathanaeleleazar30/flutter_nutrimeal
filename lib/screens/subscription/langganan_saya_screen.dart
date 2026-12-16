import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/menu_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/local/preferences/preferences_service.dart';
import '../../data/models/checkout_slot.dart';
import '../../services/api_service.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../../widgets/nutri_meal_image.dart';
import '../address_screen.dart';
import 'langganan_katalog_screen.dart';

class LanggananSayaScreen extends StatefulWidget {
  final bool showBottomNav;

  const LanggananSayaScreen({super.key, this.showBottomNav = true});

  @override
  State<LanggananSayaScreen> createState() => _LanggananSayaScreenState();
}

class _LanggananSayaScreenState extends State<LanggananSayaScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _subscription;
  CheckoutSlotsResponse _checkoutSlots =
      CheckoutSlotsResponse.fallbackFromWibNow();
  final Map<String, String> _selectedMealIdsByBatch = {};

  String get _todayIsoWib {
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final y = wib.year.toString().padLeft(4, '0');
    final m = wib.month.toString().padLeft(2, '0');
    final d = wib.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _activeScheduleDayNameWib() {
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    const names = {
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
    };
    return names[wib.weekday] ?? 'Senin';
  }

  bool get _isWeekendWib {
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    return wib.weekday == DateTime.saturday || wib.weekday == DateTime.sunday;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSubscription();
    });
  }

  Future<void> _loadSubscription() async {
    final auth = context.read<AuthController>();
    final menu = context.read<NutriMealMenuController>();
    final customerId = auth.customerId;
    setState(() => _isLoading = true);

    try {
      final targetDay = _activeScheduleDayNameWib();
      final results = await Future.wait([
        ApiService.instance.fetchSubscriptions(customerId),
        ApiService.instance.fetchCheckoutSlots(authToken: auth.authToken),
        menu.fetchMenusFromApi(),
        menu.fetchMenusByDay(targetDay, silent: true),
      ]);
      final list = results[0] as List<Map<String, dynamic>>;
      final slots = results[1] as CheckoutSlotsResponse;

      Map<String, dynamic>? activeSub = list.firstWhere(
        (s) => (s['status'] ?? '').toString() != 'Selesai',
        orElse: () => list.isNotEmpty ? list.first : {},
      );
      if (activeSub.isEmpty) {
        activeSub = null;
      }

      final Map<String, String> resolvedSelections = {};
      if (activeSub != null) {
        final subId = activeSub['id']?.toString() ?? 'default';
        final localMap =
            await PreferencesService.instance.getSubscriptionMealSelections(
          subId,
        );
        final todayKey = _todayIsoWib;
        for (final entry in localMap.entries) {
          if (entry.key.startsWith('${todayKey}_')) {
            final batchKey = entry.key.substring(todayKey.length + 1);
            resolvedSelections[batchKey] = entry.value;
          }
        }

        // Sinkronisasi dari backend jika endpoint daily-selections sudah tersedia
        final remoteDaily =
            await ApiService.instance.fetchSubscriptionDailySelections(
          subId,
          date: todayKey,
          authToken: auth.authToken,
        );
        if (remoteDaily != null) {
          final rawSelections = remoteDaily['selections'];
          if (rawSelections is List) {
            for (final item in rawSelections) {
              if (item is Map) {
                final b = CheckoutSlot.normalizeBatch(
                  item['delivery_batch']?.toString() ?? item['batch']?.toString(),
                );
                final mealId = item['meal_id']?.toString();
                if (mealId != null && mealId.isNotEmpty) {
                  resolvedSelections[b] = mealId;
                }
              }
            }
          } else if (rawSelections is Map) {
            for (final entry in rawSelections.entries) {
              final b = CheckoutSlot.normalizeBatch(entry.key.toString());
              final mealId = entry.value?.toString();
              if (mealId != null && mealId.isNotEmpty) {
                resolvedSelections[b] = mealId;
              }
            }
          }
        }
      }

      if (mounted) {
        menu.setActiveSubscription(activeSub);
        setState(() {
          _subscription = activeSub;
          _checkoutSlots = slots;
          _selectedMealIdsByBatch
            ..clear()
            ..addAll(resolvedSelections);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _togglePause() async {
    if (_subscription == null) return;
    final subId = _subscription!['id']?.toString() ?? '';
    final currentStatus = _subscription!['status']?.toString() ?? 'Aktif';
    final newStatus = currentStatus == 'Aktif' ? 'Dijeda' : 'Aktif';

    final ok = await ApiService.instance.updateSubscriptionStatus(
      subId,
      status: newStatus,
    );

    if (ok) {
      setState(() {
        _subscription!['status'] = newStatus;
      });
      if (mounted) {
        context.read<NutriMealMenuController>().setActiveSubscription(
          _subscription,
        );
      }
    }

    if (mounted) {
      CenterFeedbackToast.showSuccess(
        context,
        message: 'Status langganan berhasil diubah menjadi: $newStatus',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Top App Bar
            _buildHeader(context),

            // Main Content
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadSubscription,
                color: AppColors.primaryGreen,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 60),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primaryGreen,
                            ),
                          ),
                        )
                      : _subscription == null
                      ? _buildEmptySubscriptionState()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Active Package Card
                            _buildActivePackageCard(),
                            const SizedBox(height: 18),

                            // 2. Pilihan Menu Harian Langganan (Siang / Malam)
                            _buildDailyMealSelectionSection(context),
                            const SizedBox(height: 18),

                            // 3. Jadwal Pengantaran Section
                            _buildTodayScheduleSection(),
                            const SizedBox(height: 18),

                            // 4. Alamat Pengantaran Section
                            _buildDeliveryAddressSection(context),
                            const SizedBox(height: 20),

                            // 5. Button: Jadwal & Menu Bulanan
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.pushNamed(context, '/jadwal');
                                },
                                icon: const Icon(
                                  Icons.calendar_month_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  'Jadwal & Menu Bulanan',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F8A50),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySubscriptionState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              color: Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              size: 42,
              color: AppColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Belum Ada Langganan Aktif',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Nikmati makanan katering sehat terjadwal setiap hari langsung diantar ke rumah atau kantormu.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF64748B),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LanggananKatalogScreen(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'Lihat Katalog Paket Langganan',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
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
            onTap: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil('/home', (route) => false);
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
          Expanded(
            child: Text(
              'Langganan Saya',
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

  Widget _buildActivePackageCard() {
    final sub = _subscription!;
    final pkgName = sub['package_name'] ?? 'Paket Langganan';
    final slot = sub['meal_slot'] ?? 'Siang & Malam';
    final status = sub['status'] ?? 'Aktif';
    final isPaused = status == 'Dijeda';

    final totalDays = int.tryParse('${sub['total_days']}') ?? 30;
    final daysRemaining = int.tryParse('${sub['days_remaining']}') ?? 0;
    final daysUsed = (totalDays - daysRemaining).clamp(0, totalDays);
    final progressVal = totalDays > 0
        ? (daysUsed / totalDays).clamp(0.0, 1.0)
        : 0.0;
    final percent = (progressVal * 100).round();

    final rawTotalPortions = int.tryParse(
      '${sub['total_portions'] ?? sub['portions_total'] ?? ''}',
    );
    final mealsPerDay = (slot.toLowerCase().contains('siang') &&
            slot.toLowerCase().contains('malam'))
        ? 2
        : 1;
    final totalPortions = rawTotalPortions ?? (totalDays * mealsPerDay);
    final rawRemPortions = int.tryParse(
      '${sub['remaining_portions'] ?? sub['portions_remaining'] ?? ''}',
    );
    final remainingPortions =
        rawRemPortions ?? (daysRemaining * mealsPerDay).clamp(0, totalPortions);

    final startDate = _formatDateWib(sub['start_date']?.toString());
    final endDate = _formatDateWib(sub['end_date']?.toString());

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPaused ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isPaused
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isPaused
                            ? const Color(0xFFD97706)
                            : const Color(0xFF16A34A),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPaused ? 'Langganan Dijeda' : 'Aktif Berlangganan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isPaused
                            ? const Color(0xFF92400E)
                            : const Color(0xFF166534),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: _togglePause,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isPaused
                        ? const Color(0xFFF0FDF4)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isPaused
                          ? const Color(0xFFBBF7D0)
                          : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Text(
                    isPaused ? 'Lanjutkan' : 'Jeda',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isPaused
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Title
          Text(
            pkgName,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),

          // Structured 3-column metrics strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _buildStatCell(label: 'Sesi', value: slot),
                  ),
                  const VerticalDivider(
                    width: 16,
                    thickness: 1,
                    color: Color(0xFFE2E8F0),
                  ),
                  Expanded(
                    child: _buildStatCell(
                      label: 'Sisa Porsi',
                      value: '$remainingPortions/$totalPortions',
                    ),
                  ),
                  const VerticalDivider(
                    width: 16,
                    thickness: 1,
                    color: Color(0xFFE2E8F0),
                  ),
                  Expanded(
                    child: _buildStatCell(
                      label: 'Sisa Hari',
                      value: '$daysRemaining/$totalDays',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Progress Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '$daysUsed dari $totalDays Hari Berjalan',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$percent% Selesai',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F8A50),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progressVal,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF0F8A50),
              ),
              minHeight: 6,
            ),
          ),
          const Divider(height: 22, color: Color(0xFFF1F5F9)),

          // Dates Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Mulai: $startDate',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Berakhir: $endDate',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle({
    required String title,
    String? subtitle,
    Widget? trailing,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              color: const Color(0xFF64748B),
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  bool _includesLunch(String slotStr) {
    final s = slotStr.toLowerCase();
    if (s.contains('siang') || s.contains('pagi') || s.contains('lengkap')) {
      return true;
    }
    if (s.contains('malam') || s.contains('sore')) return false;
    return true;
  }

  bool _includesDinner(String slotStr) {
    final s = slotStr.toLowerCase();
    return s.contains('malam') || s.contains('sore') || s.contains('lengkap');
  }

  MenuItem? _findBestSeller(List<MenuItem> meals) {
    if (meals.isEmpty) return null;
    MenuItem best = meals.first;
    for (final m in meals.skip(1)) {
      if (m.orderCount > best.orderCount) {
        best = m;
      }
    }
    return best;
  }

  Future<void> _saveMealSelectionForBatch(String batch, MenuItem meal) async {
    if (_subscription == null) return;
    final auth = context.read<AuthController>();
    final subId = _subscription!['id']?.toString() ?? 'default';
    final todayKey = _todayIsoWib;

    setState(() {
      _selectedMealIdsByBatch[batch] = meal.id;
    });

    final currentMap =
        await PreferencesService.instance.getSubscriptionMealSelections(subId);
    currentMap['${todayKey}_$batch'] = meal.id;
    await PreferencesService.instance.saveSubscriptionMealSelections(
      subId,
      currentMap,
    );

    final res = await ApiService.instance.selectSubscriptionMeal(
      subId: subId,
      date: todayKey,
      batch: batch,
      mealId: meal.id,
      authToken: auth.authToken,
    );

    if (!mounted) return;
    if (res.success) {
      CenterFeedbackToast.showSuccess(
        context,
        message: 'Menu ${meal.name} dipilih untuk sesi $batch hari ini.',
      );
    } else if (res.message.contains('ditutup')) {
      CenterFeedbackToast.showError(context, message: res.message);
    } else {
      CenterFeedbackToast.showSuccess(
        context,
        message: 'Menu ${meal.name} disimpan untuk sesi $batch hari ini.',
      );
    }
  }

  void _showMealChoiceSheet({
    required String batch,
    required String sessionTitle,
    required List<MenuItem> options,
    required String? currentSelectedId,
    required MenuItem? bestSeller,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih Menu $sessionTitle',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                bestSeller != null
                    ? 'Jika tidak memilih hingga batas waktu, otomatis dikirim ${bestSeller.name} (Best Seller).'
                    : 'Pilih menu favorit Anda dari jadwal sesi ini.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: options.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final meal = options[idx];
                    final isBestSeller =
                        bestSeller != null && meal.id == bestSeller.id;
                    final isSelected = currentSelectedId == meal.id ||
                        (currentSelectedId == null && isBestSeller);

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(ctx);
                        _saveMealSelectionForBatch(batch, meal);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFF0FDF4)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFE2E8F0),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 54,
                                height: 54,
                                child: NutriMealImage(
                                  imageUrl: meal.imageUrl,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          meal.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                      ),
                                      if (isBestSeller) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF3C7),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Best Seller',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFFB45309),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${meal.calories} kkal • ${meal.category}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: isSelected
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFCBD5E1),
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDailyMealSelectionSection(BuildContext context) {
    final sub = _subscription!;
    final slotLabel = (sub['meal_slot'] ?? 'Siang & Malam').toString();
    final isPaused = (sub['status'] ?? 'Aktif').toString() == 'Dijeda';
    final menuController = context.watch<NutriMealMenuController>();

    final targetDay = _activeScheduleDayNameWib();
    final dayMeals = menuController.getMealsForScheduleDay(targetDay);

    final lunchMeals = dayMeals
        .where((m) => !m.isDinnerDelivery || m.isBothSessionsDelivery)
        .toList();
    final dinnerMeals = dayMeals
        .where((m) => m.isDinnerDelivery || m.isBothSessionsDelivery)
        .toList();

    final includeLunch = _includesLunch(slotLabel);
    final includeDinner = _includesDinner(slotLabel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Menu Langganan ($targetDay)',
          subtitle: isPaused
              ? 'Langganan sedang dijeda. Pengiriman otomatis berhenti sementara sampai Anda menekan Lanjutkan.'
              : 'Jika tersedia lebih dari 1 menu pada sesi yang sama, pilih sebelum batas checkout atau otomatis dikirim menu Best Seller.',
          trailing: _isWeekendWib
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Jadwal Senin',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF475569),
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 10),
        if (includeLunch) ...[
          _buildSessionMealCard(
            batch: 'Pagi/Siang',
            title: 'Makan Siang',
            meals: lunchMeals,
            isPaused: isPaused,
          ),
          if (includeDinner) const SizedBox(height: 10),
        ],
        if (includeDinner)
          _buildSessionMealCard(
            batch: 'Sore/Malam',
            title: 'Makan Malam',
            meals: dinnerMeals,
            isPaused: isPaused,
          ),
      ],
    );
  }

  Widget _buildSessionMealCard({
    required String batch,
    required String title,
    required List<MenuItem> meals,
    required bool isPaused,
  }) {
    final slot = _checkoutSlots.findByBatch(batch);
    final isOpen = (slot?.isOpen ?? false) && !_isWeekendWib && !isPaused;
    final cutoffText = slot?.cutoffWindow ??
        (batch == 'Sore/Malam' ? '13:00–17:00 WIB' : '00:00–11:00 WIB');
    final scheduleText = slot?.deliverySchedule ??
        (batch == 'Sore/Malam' ? '18:00 - 19:00 WIB' : '12:00 - 13:00 WIB');

    final bestSeller = _findBestSeller(meals);
    final chosenId = _selectedMealIdsByBatch[batch];
    MenuItem? chosenMeal;
    if (chosenId != null) {
      for (final m in meals) {
        if (m.id == chosenId) {
          chosenMeal = m;
          break;
        }
      }
    }
    final displayMeal = chosenMeal ?? bestSeller;
    final hasMultipleChoices = meals.length > 1;
    final isAutoBestSeller =
        hasMultipleChoices && chosenMeal == null && bestSeller != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOpen ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: batch == 'Sore/Malam'
                            ? const Color(0xFFF1F5F9)
                            : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$title • $scheduleText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: batch == 'Sore/Malam'
                              ? const Color(0xFF334155)
                              : const Color(0xFF15803D),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isPaused
                      ? const Color(0xFFFEF3C7)
                      : isOpen
                      ? const Color(0xFFF0FDF4)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isPaused
                      ? 'Dijeda'
                      : isOpen
                      ? 'Bisa Pilih Menu'
                      : 'Terkunci',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isPaused
                        ? const Color(0xFF92400E)
                        : isOpen
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (displayMeal == null)
            Text(
              'Belum ada menu terjadwal untuk sesi $title hari ini.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            )
          else ...[
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: NutriMealImage(
                      imageUrl: displayMeal.imageUrl,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayMeal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isAutoBestSeller
                            ? 'Otomatis Best Seller • ${displayMeal.calories} kkal'
                            : (chosenMeal != null
                                  ? 'Pilihan Anda • ${displayMeal.calories} kkal'
                                  : 'Menu Sesuai Jadwal • ${displayMeal.calories} kkal'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isAutoBestSeller
                              ? const Color(0xFFB45309)
                              : const Color(0xFF15803D),
                        ),
                      ),
                      if (hasMultipleChoices) ...[
                        const SizedBox(height: 2),
                        Text(
                          isOpen
                              ? 'Batas ubah pilihan: $cutoffText'
                              : 'Batas pilih ($cutoffText) selesai',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (hasMultipleChoices && isOpen) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 36,
                child: OutlinedButton(
                  onPressed: () => _showMealChoiceSheet(
                    batch: batch,
                    sessionTitle: title,
                    options: meals,
                    currentSelectedId: chosenMeal?.id,
                    bestSeller: bestSeller,
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF0F8A50)),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    chosenMeal != null
                        ? 'Ganti Pilihan Menu'
                        : 'Pilih Menu ($title)',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F8A50),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  String _formatDateWib(String? raw) {
    if (raw == null || raw.trim().isEmpty || raw.trim() == '-') return '-';
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw.trim();
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    final dd = wib.day.toString().padLeft(2, '0');
    return '$dd ${kShortMonthsId[wib.month - 1]} ${wib.year}';
  }

  String _resolveUpcomingDeliveryText(Map<String, dynamic> sub) {
    final status = (sub['status'] ?? 'Aktif').toString();
    if (status == 'Dijeda') {
      return 'Langganan dijeda — pengantaran dihentikan sementara';
    }
    final slotLabel = (sub['meal_slot'] ?? 'Siang & Malam').toString();
    final hasLunch = _includesLunch(slotLabel);
    final hasDinner = _includesDinner(slotLabel);

    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final isWeekend =
        wib.weekday == DateTime.saturday || wib.weekday == DateTime.sunday;
    if (isWeekend) {
      if (hasLunch) return '12:00 - 13:00 WIB (Makan Siang • Senin)';
      return '18:00 - 19:00 WIB (Makan Malam • Senin)';
    }

    final minutes = wib.hour * 60 + wib.minute;
    final backendSlot = (sub['delivery_time_slot'] ?? '').toString().trim();
    if (backendSlot.isNotEmpty &&
        !backendSlot.contains('11.30') &&
        !backendSlot.contains('19:30') &&
        !backendSlot.contains('Slot Utama')) {
      final lower = backendSlot.toLowerCase();
      if ((minutes < 13 * 60 && lower.contains('siang')) ||
          (minutes >= 13 * 60 && minutes < 19 * 60 && lower.contains('malam')) ||
          (minutes >= 19 * 60 &&
              (lower.contains('besok') || lower.contains('senin')))) {
        return backendSlot;
      }
    }
    if (hasLunch && minutes < 13 * 60) {
      return '12:00 - 13:00 WIB (Makan Siang Hari Ini)';
    }
    if (hasDinner && minutes < 19 * 60) {
      return '18:00 - 19:00 WIB (Makan Malam Hari Ini)';
    }
    final nextDayLabel = wib.weekday == DateTime.friday ? 'Senin' : 'Besok';
    if (hasLunch) {
      return '12:00 - 13:00 WIB (Makan Siang • $nextDayLabel)';
    }
    return '18:00 - 19:00 WIB (Makan Malam • $nextDayLabel)';
  }

  Widget _buildTodayScheduleSection() {
    final sub = _subscription!;
    final timeSlot = _resolveUpcomingDeliveryText(sub);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(title: 'Waktu Pengantaran'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.access_time_rounded,
                  color: Color(0xFF0F8A50),
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  timeSlot,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDeliveryAddressSection(BuildContext context) {
    final sub = _subscription;
    final menuController = context.watch<NutriMealMenuController>();
    final rawSubAddr = sub?['address']?.toString().trim() ?? '';
    final address = (rawSubAddr.isNotEmpty &&
            rawSubAddr != 'Alamat pengantaran terdaftar')
        ? rawSubAddr
        : menuController.deliveryAddress.fullAddress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(title: 'Alamat Pengantaran'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  color: Color(0xFF0F8A50),
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Lokasi Pengiriman',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AddressScreen(),
                              ),
                            ).then((_) => _loadSubscription());
                          },
                          child: Text(
                            'Ganti',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F8A50),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      address,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
