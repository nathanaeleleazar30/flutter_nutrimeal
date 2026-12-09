import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/menu_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/main_top_bar.dart';
import '../menu/menu_detail_screen.dart';

export '../../data/schedule_data.dart';

class JadwalScreen extends StatefulWidget {
  final VoidCallback? onCartTap;
  final VoidCallback? onProfileTap;

  const JadwalScreen({super.key, this.onCartTap, this.onProfileTap});

  @override
  State<JadwalScreen> createState() => _JadwalScreenState();
}

class _JadwalScreenState extends State<JadwalScreen> {
  late int _selectedDayIndex;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDayIndex = (now.weekday >= 1 && now.weekday <= 5)
        ? (now.weekday - 1)
        : 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final dayName = NutriMealMenuController.menuWeekDays[_selectedDayIndex];
      final menu = context.read<NutriMealMenuController>();
      final auth = context.read<AuthController>();
      menu.fetchMenusByDay(dayName);
      menu.refreshActiveSubscription(auth.customerId);
    });
  }

  Future<void> _onSelectDay(int index) async {
    setState(() => _selectedDayIndex = index);
    final dayName = NutriMealMenuController.menuWeekDays[index];
    await context.read<NutriMealMenuController>().fetchMenusByDay(dayName);
  }

  Future<void> _handleRefresh() async {
    final dayName = NutriMealMenuController.menuWeekDays[_selectedDayIndex];
    final menu = context.read<NutriMealMenuController>();
    final auth = context.read<AuthController>();
    await Future.wait([
      menu.fetchMenusByDay(dayName),
      menu.refreshActiveSubscription(auth.customerId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final menuController = context.watch<NutriMealMenuController>();
    final schedules = menuController.cateringSchedules;
    final safeIndex = _selectedDayIndex.clamp(
      0,
      NutriMealMenuController.menuWeekDays.length - 1,
    );
    final activeDayName = NutriMealMenuController.menuWeekDays[safeIndex];
    final dayMeals = menuController.getMealsForScheduleDay(activeDayName);
    final isLoading =
        menuController.isLoadingDayMenu &&
        !menuController.hasFetchedScheduleDay(activeDayName);

    final lunchMeals = dayMeals
        .where((m) => !m.isDinnerDelivery || m.isBothSessionsDelivery)
        .toList();
    final dinnerMeals = dayMeals
        .where((m) => m.isDinnerDelivery || m.isBothSessionsDelivery)
        .toList();

    MenuItem? bestSellerOf(List<MenuItem> list) {
      if (list.length <= 1) return null;
      var best = list.first;
      for (final m in list.skip(1)) {
        if (m.orderCount > best.orderCount) best = m;
      }
      return best;
    }

    final lunchBestSeller = bestSellerOf(lunchMeals);
    final dinnerBestSeller = bestSellerOf(dinnerMeals);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Section with Mint Tint (matching Galeri Menu header)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFDCFCE7), Color(0xFFF8FAFC)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Brand Top Bar
                  MainTopBar(
                    onCartTap: widget.onCartTap,
                    onProfileTap: widget.onProfileTap,
                  ),
                  const SizedBox(height: 12),

                  // Headline & Subtitle
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jadwal Menu',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Cek jadwal katering sehat mingguanmu.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),

            // Horizontal Calendar Bar (Senin s/d Jumat - Rata Penuh)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: List.generate(schedules.length, (index) {
                  final schedule = schedules[index];
                  final isSelected = safeIndex == index;

                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: index == schedules.length - 1 ? 0 : 6,
                      ),
                      child: GestureDetector(
                        onTap: () => _onSelectDay(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF0F5132)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF0F5132,
                                      ).withValues(alpha: 0.25),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                schedule.dayName,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white70
                                      : const Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${schedule.dayNumber}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Meal Schedule Cards
            Expanded(
              child: RefreshIndicator(
                onRefresh: _handleRefresh,
                color: const Color(0xFF0F5132),
                child: isLoading && dayMeals.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0F5132),
                        ),
                      )
                    : dayMeals.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.45,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFDCFCE7),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.event_busy_rounded,
                                        size: 34,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      'Belum ada menu terjadwal untuk hari ini',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        color: AppColors.textDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Tarik layar ke bawah atau pilih hari lain (Senin–Jumat).',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        children: [
                          if (lunchMeals.isNotEmpty) ...[
                            _buildSessionHeader(
                              'Makan Siang',
                              isLunch: true,
                              optionCount: lunchMeals.length,
                              hasActiveSubscription:
                                  menuController.hasActiveSubscription,
                            ),
                            const SizedBox(height: 8),
                            ...lunchMeals.map(
                              (meal) => _buildMealCard(
                                meal,
                                sessionLabel: 'Makan Siang',
                                isLunch: true,
                                isBestSellerDefault:
                                    lunchBestSeller?.id == meal.id,
                              ),
                            ),
                          ],
                          if (dinnerMeals.isNotEmpty) ...[
                            if (lunchMeals.isNotEmpty)
                              const SizedBox(height: 6),
                            _buildSessionHeader(
                              'Makan Malam',
                              isLunch: false,
                              optionCount: dinnerMeals.length,
                              hasActiveSubscription:
                                  menuController.hasActiveSubscription,
                            ),
                            const SizedBox(height: 8),
                            ...dinnerMeals.map(
                              (meal) => _buildMealCard(
                                meal,
                                sessionLabel: 'Makan Malam',
                                isLunch: false,
                                isBestSellerDefault:
                                    dinnerBestSeller?.id == meal.id,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionHeader(
    String title, {
    required bool isLunch,
    int optionCount = 1,
    bool hasActiveSubscription = false,
  }) {
    final cutoffHint = isLunch ? '11:00 WIB' : '17:00 WIB';
    final showSubHint = hasActiveSubscription && optionCount > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isLunch ? Icons.wb_sunny_rounded : Icons.nightlight_round,
              size: 16,
              color: isLunch ? const Color(0xFF059669) : const Color(0xFF4F46E5),
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            if (showSubHint) ...[
              const Spacer(),
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, '/langganan-saya'),
                child: Text(
                  'Atur di Langganan →',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F8A50),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (showSubHint) ...[
          const SizedBox(height: 4),
          Text(
            'Tersedia $optionCount pilihan menu. Pelanggan langganan bisa memilih sebelum $cutoffHint atau otomatis dikirim Best Seller.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMealCard(
    MenuItem meal, {
    required String sessionLabel,
    required bool isLunch,
    bool isBestSellerDefault = false,
  }) {
    final displayTags = meal.tags.isNotEmpty
        ? meal.tags
        : <String>[meal.category, '${meal.calories} kkal'];

    return GestureDetector(
      onTap: () {
        context.read<NutriMealMenuController>().selectMenuItem(meal);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MenuDetailScreen(item: meal)),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Food Image with Slot Badge
            Stack(
              children: [
                SizedBox(
                  height: 170,
                  width: double.infinity,
                  child: Image.network(
                    meal.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: const Color(0xFFDCFCE7),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.restaurant_rounded,
                        size: 48,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isLunch
                              ? const Color(0xFF059669)
                              : const Color(0xFF4F46E5),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isLunch
                                  ? Icons.wb_sunny_rounded
                                  : Icons.nightlight_round,
                              color: Colors.white,
                              size: 13,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              sessionLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isBestSellerDefault) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Best Seller',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            // Card Content
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meal.name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Tags Wrap
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: displayTags.map((tag) {
                      final isCalorie = tag.contains('kkal');
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isCalorie
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tag,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isCalorie
                                ? const Color(0xFF475569)
                                : const Color(0xFF16A34A),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // Time Row
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        size: 15,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          meal.deliveryTime,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
