class ScheduledMeal {
  final String slotType; // 'Makan Siang' | 'Makan Malam'
  final String title;
  final String imageUrl;
  final List<String> tags;
  final String deliveryTime;
  final int calories;

  const ScheduledMeal({
    required this.slotType,
    required this.title,
    required this.imageUrl,
    required this.tags,
    required this.deliveryTime,
    required this.calories,
  });
}

class DaySchedule {
  final String dayName;
  final int dayNumber;
  final List<ScheduledMeal> meals;

  const DaySchedule({
    required this.dayName,
    required this.dayNumber,
    required this.meals,
  });
}

/// Helper untuk menghasilkan jadwal katering Senin s/d Jumat secara REAL-TIME
/// berdasarkan data menu dari backend tanpa data dummy hardcoded.
List<DaySchedule> buildRealtimeCateringSchedules({
  List<dynamic>? dynamicMeals,
}) {
  final now = DateTime.now();
  // Jika hari Sabtu (6) atau Minggu (7), ambil Senin minggu berikutnya
  final int offsetToMonday = (now.weekday <= 5)
      ? (1 - now.weekday)
      : (8 - now.weekday);
  final mondayDate = now.add(Duration(days: offsetToMonday));

  const weekDays = [
    {'short': 'Sen', 'full': 'senin'},
    {'short': 'Sel', 'full': 'selasa'},
    {'short': 'Rab', 'full': 'rabu'},
    {'short': 'Kam', 'full': 'kamis'},
    {'short': 'Jum', 'full': 'jumat'},
  ];

  return List.generate(5, (index) {
    final dayInfo = weekDays[index];
    final dayDate = mondayDate.add(Duration(days: index));
    final List<ScheduledMeal> scheduledMeals = [];

    if (dynamicMeals != null && dynamicMeals.isNotEmpty) {
      final matching = dynamicMeals.where((m) {
        final avail = m.availability;
        if (avail != null &&
            avail.scheduledDays is List &&
            (avail.scheduledDays as List).isNotEmpty) {
          return (avail.scheduledDays as List).any(
            (d) => d.toString().trim().toLowerCase() == dayInfo['full'],
          );
        }
        final sch = (m.schedule ?? '').toString().toLowerCase();
        const weekdays = [
          'senin',
          'selasa',
          'rabu',
          'kamis',
          'jumat',
          'sabtu',
          'minggu',
        ];
        final mentionsSpecific = weekdays.any((w) => sch.contains(w));
        if (mentionsSpecific) {
          return sch.contains(dayInfo['full']!);
        }
        return sch.isEmpty ||
            sch.contains('setiap hari') ||
            sch.contains('senin - jumat') ||
            sch.contains('senin-jumat');
      }).toList();

      for (final m in matching) {
        final rawTags = m.tags is List
            ? (m.tags as List).map((e) => e.toString()).toList()
            : <String>[];
        final bool isDinner = m.isDinnerDelivery == true;
        final String slotLabel = isDinner ? 'Makan Malam' : 'Makan Siang';
        scheduledMeals.add(
          ScheduledMeal(
            slotType: slotLabel,
            title: m.name ?? 'Menu Sehat',
            imageUrl: m.imageUrl ?? '',
            tags: rawTags.isNotEmpty
                ? rawTags
                : [m.category ?? 'Sehat', '${m.calories} kkal'],
            deliveryTime: m.deliveryTime ??
                (isDinner ? '18:00 - 19:00 WIB' : '12:00 - 13:00 WIB'),
            calories: m.calories ?? 400,
          ),
        );
      }
      scheduledMeals.sort((a, b) {
        final aRank = a.slotType == 'Makan Siang' ? 0 : 1;
        final bRank = b.slotType == 'Makan Siang' ? 0 : 1;
        return aRank.compareTo(bRank);
      });
    }

    return DaySchedule(
      dayName: dayInfo['short']!,
      dayNumber: dayDate.day,
      meals: scheduledMeals,
    );
  });
}
