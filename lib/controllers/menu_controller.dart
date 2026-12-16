import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/api_config.dart';
import '../data/local/preferences/preferences_service.dart';
import '../data/models/ai_planner_models.dart';
import '../data/models/checkout_slot.dart';
import '../data/models/qris_payment.dart';
import '../data/repositories/meal_repository.dart';
import '../data/schedule_data.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/payment_service.dart';

class NutritionInfo {
  final int calories;
  final String protein;
  final String fat;
  final String carbs;

  const NutritionInfo({
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  Map<String, dynamic> toJson() => {
    'calories': calories,
    'protein': protein,
    'fat': fat,
    'carbs': carbs,
  };

  factory NutritionInfo.fromJson(Map<String, dynamic> json, int calories) {
    return NutritionInfo(
      calories: calories,
      protein: json['protein']?.toString() ?? '30g',
      fat: json['fat']?.toString() ?? '10g',
      carbs: json['carbs']?.toString() ?? '40g',
    );
  }
}

class MealAvailability {
  final bool canOrderNow;
  final String? nextAvailableDay;
  final String? nextAvailableDateLabel;
  final String? nextAvailableTime;
  final String? nextAvailableLabel;
  final List<String> scheduledDays;
  final String? session;

  const MealAvailability({
    required this.canOrderNow,
    this.nextAvailableDay,
    this.nextAvailableDateLabel,
    this.nextAvailableTime,
    this.nextAvailableLabel,
    this.scheduledDays = const [],
    this.session,
  });

  factory MealAvailability.fromJson(Map<String, dynamic> json) {
    final rawCanOrder = json['can_order_now'];
    bool canOrder;
    if (rawCanOrder is bool) {
      canOrder = rawCanOrder;
    } else if (rawCanOrder is num) {
      canOrder = rawCanOrder != 0;
    } else if (rawCanOrder != null) {
      final s = rawCanOrder.toString().trim().toLowerCase();
      canOrder = s == 'true' || s == '1';
    } else {
      canOrder = true;
    }

    String? cleanStr(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty ? null : s;
    }

    List<String> parsedDays = [];
    final rawDays = json['scheduled_days'];
    if (rawDays is List) {
      parsedDays = rawDays
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (rawDays is String && rawDays.trim().isNotEmpty) {
      parsedDays = rawDays
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return MealAvailability(
      canOrderNow: canOrder,
      nextAvailableDay: cleanStr(json['next_available_day']),
      nextAvailableDateLabel: cleanStr(json['next_available_date_label']),
      nextAvailableTime: cleanStr(json['next_available_time']),
      nextAvailableLabel: cleanStr(json['next_available_label']),
      scheduledDays: parsedDays,
      session: cleanStr(json['session']),
    );
  }

  Map<String, dynamic> toJson() => {
    'can_order_now': canOrderNow,
    'next_available_day': nextAvailableDay,
    'next_available_date_label': nextAvailableDateLabel,
    'next_available_time': nextAvailableTime,
    'next_available_label': nextAvailableLabel,
    'scheduled_days': scheduledDays,
    'session': session,
  };

  String get formattedNextAvailableText {
    if (nextAvailableLabel != null && nextAvailableLabel!.trim().isNotEmpty) {
      return nextAvailableLabel!.trim();
    }
    final dateParts = <String>[
      if (nextAvailableDay != null && nextAvailableDay!.trim().isNotEmpty)
        nextAvailableDay!.trim(),
      if (nextAvailableDateLabel != null &&
          nextAvailableDateLabel!.trim().isNotEmpty)
        nextAvailableDateLabel!.trim(),
    ];
    final dateStr = dateParts.join(', ');
    final timeStr = nextAvailableTime?.trim() ?? '';
    if (dateStr.isNotEmpty && timeStr.isNotEmpty) {
      return '$dateStr • $timeStr';
    }
    if (dateStr.isNotEmpty) return dateStr;
    if (timeStr.isNotEmpty) return timeStr;
    return 'Belum dijadwalkan';
  }
}

class MenuItem {
  final String id;
  final String name;
  final String category;
  final int calories;
  final int price;
  final String imageUrl;
  final String description;
  final List<String> tags;
  final String schedule;
  final String deliveryTime;
  final int? discountPercent;
  final int orderCount;
  final NutritionInfo nutrition;
  final MealAvailability? availability;

  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.calories,
    required this.price,
    required this.imageUrl,
    required this.description,
    required this.tags,
    required this.schedule,
    required this.deliveryTime,
    this.discountPercent,
    this.orderCount = 0,
    required this.nutrition,
    this.availability,
  });

  bool get canOrderNow => availability?.canOrderNow ?? true;

  String get nextAvailableDisplay =>
      availability?.formattedNextAvailableText ?? 'Belum dijadwalkan';

  MenuItem copyWith({MealAvailability? availability, int? orderCount}) {
    return MenuItem(
      id: id,
      name: name,
      category: category,
      calories: calories,
      price: price,
      imageUrl: imageUrl,
      description: description,
      tags: tags,
      schedule: schedule,
      deliveryTime: deliveryTime,
      discountPercent: discountPercent,
      orderCount: orderCount ?? this.orderCount,
      nutrition: nutrition,
      availability: availability ?? this.availability,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'calories': calories,
    'price': price,
    'image_url': imageUrl,
    'description': description,
    'tags': tags,
    'schedule': schedule,
    'delivery_time': deliveryTime,
    'discount_percent': discountPercent,
    'order_count': orderCount,
    'protein': nutrition.protein,
    'fat': nutrition.fat,
    'carbs': nutrition.carbs,
    if (availability != null) 'availability': availability!.toJson(),
  };

  static String normalizeDeliveryTime(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return '12:00 - 13:00 WIB';
    final lower = trimmed.toLowerCase();
    if (lower.contains('11:30') ||
        lower.contains('11.30') ||
        lower.contains('12.00')) {
      return '12:00 - 13:00 WIB';
    }
    if (lower.contains('19:30') ||
        lower.contains('19.30') ||
        lower.contains('18.00') ||
        lower.contains('19.00')) {
      return '18:00 - 19:00 WIB';
    }
    return trimmed;
  }

  factory MenuItem.fromJson(Map<String, dynamic> json, {String? baseUrl}) {
    List<String> parsedTags = [];
    if (json['tags'] is List) {
      parsedTags = (json['tags'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (json['tags'] is String &&
        (json['tags'] as String).trim().isNotEmpty) {
      parsedTags = (json['tags'] as String)
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawImg = (json['image_url'] ?? json['imageUrl'])?.toString();
    final resolvedImg = ApiConfig.resolveImageUrl(
      rawImg,
      activeBaseUrl: baseUrl,
    );

    final cal = int.tryParse(json['calories']?.toString() ?? '0') ?? 0;
    final prc = int.tryParse(json['price']?.toString() ?? '0') ?? 0;
    final rawDiscount = json['discount_percent'] ?? json['discountPercent'];
    final disc = int.tryParse(rawDiscount?.toString() ?? '0') ?? 0;
    final rawOrderCount =
        json['order_count'] ??
        json['orders_count'] ??
        json['total_orders'] ??
        json['sold_count'] ??
        json['popularity'] ??
        0;
    final parsedOrderCount = int.tryParse(rawOrderCount.toString()) ?? 0;

    final rawAvail = json['availability'];
    final MealAvailability? parsedAvailability = rawAvail is Map
        ? MealAvailability.fromJson(Map<String, dynamic>.from(rawAvail))
        : null;

    return MenuItem(
      id:
          json['id']?.toString() ??
          'item-${DateTime.now().millisecondsSinceEpoch}',
      name: json['name']?.toString() ?? 'Menu Sehat',
      category: json['category']?.toString() ?? 'Lainnya',
      calories: cal,
      price: prc,
      discountPercent: disc > 0 ? disc : null,
      orderCount: parsedOrderCount,
      imageUrl: resolvedImg,
      description:
          json['description']?.toString() ??
          'Menu lezat bergizi seimbang dari NutriMeal.',
      tags: parsedTags,
      schedule: json['schedule']?.toString() ?? 'Setiap Hari',
      deliveryTime: normalizeDeliveryTime(
        json['delivery_time']?.toString() ?? json['deliveryTime']?.toString(),
      ),
      nutrition: NutritionInfo(
        calories: cal,
        protein: json['protein']?.toString() ?? '30g',
        fat: json['fat']?.toString() ?? '10g',
        carbs: json['carbs']?.toString() ?? '45g',
      ),
      availability: parsedAvailability,
    );
  }

  bool get isDinnerDelivery {
    final sessionLower = (availability?.session ?? '').trim().toLowerCase();
    if (sessionLower.isNotEmpty && !isBothSessionsDelivery) {
      return sessionLower.contains('malam') ||
          sessionLower.contains('sore') ||
          sessionLower.contains('dinner');
    }
    final lower = deliveryTime.toLowerCase();
    return (lower.contains('malam') ||
            lower.contains('sore') ||
            lower.contains('dinner') ||
            lower.contains('18:') ||
            lower.contains('18.') ||
            lower.contains('19:') ||
            lower.contains('19.') ||
            lower.contains('20:') ||
            lower.contains('20.')) &&
        !isBothSessionsDelivery;
  }

  bool get isBothSessionsDelivery {
    final sessionLower = (availability?.session ?? '').trim().toLowerCase();
    if (sessionLower.isNotEmpty) {
      final sLunch =
          sessionLower.contains('siang') ||
          sessionLower.contains('pagi') ||
          sessionLower.contains('lunch');
      final sDinner =
          sessionLower.contains('malam') ||
          sessionLower.contains('sore') ||
          sessionLower.contains('dinner');
      if ((sLunch && sDinner) ||
          sessionLower.contains('semua sesi') ||
          sessionLower.contains('both')) {
        return true;
      }
      if (sLunch || sDinner) return false;
    }
    final lower = deliveryTime.toLowerCase();
    final hasLunch =
        lower.contains('siang') ||
        lower.contains('pagi') ||
        lower.contains('lunch') ||
        lower.contains('11:') ||
        lower.contains('11.') ||
        lower.contains('12:') ||
        lower.contains('12.');
    final hasDinner =
        lower.contains('malam') ||
        lower.contains('sore') ||
        lower.contains('dinner') ||
        lower.contains('18:') ||
        lower.contains('18.') ||
        lower.contains('19:') ||
        lower.contains('19.');
    return (hasLunch && hasDinner) || lower.contains('semua sesi');
  }

  bool isScheduledOnDay(String day) {
    final days = availability?.scheduledDays ?? const [];
    if (days.isNotEmpty) {
      final target = day.trim().toLowerCase();
      return days.any((d) => d.trim().toLowerCase() == target);
    }
    return matchesScheduleForDay(schedule, day);
  }

  String get deliverySessionLabel {
    if (isBothSessionsDelivery) return 'Siang & Malam';
    if (isDinnerDelivery) return 'Makan Malam';
    return 'Makan Siang';
  }

  String get deliverySessionDetail {
    if (isBothSessionsDelivery) {
      return 'Makan Siang (00:00–13:00 WIB) & Makan Malam (13:00–17:00 WIB)';
    }
    if (isDinnerDelivery) {
      return 'Makan Malam • Checkout 13:00–17:00 WIB ($deliveryTime)';
    }
    return 'Makan Siang • Checkout 00:00–13:00 WIB ($deliveryTime)';
  }

  static bool matchesScheduleForDay(String schedule, String targetDay) {
    final sch = schedule.trim().toLowerCase();
    final day = targetDay.trim().toLowerCase();
    if (day.isEmpty) return true;

    const weekdays = [
      'senin',
      'selasa',
      'rabu',
      'kamis',
      'jumat',
      'sabtu',
      'minggu',
    ];
    final mentionsSpecificDay = weekdays.any((w) => sch.contains(w));
    if (mentionsSpecificDay) {
      return sch.contains(day);
    }

    return sch.isEmpty ||
        sch.contains('setiap hari') ||
        sch.contains('senin - jumat') ||
        sch.contains('senin-jumat') ||
        sch.contains('senin s/d jumat') ||
        sch.contains('weekday');
  }
}

class CartItem {
  final MenuItem item;
  int quantity;
  final String? note;

  CartItem({required this.item, this.quantity = 1, this.note});

  int get totalPrice => item.price * quantity;
}

class DeliveryAddress {
  final String id;
  final String label;
  final String recipientName;
  final String phoneNumber;
  final String area;
  final String fullAddress;
  final String deliveryNote;
  final String addressType;
  final bool isDefault;
  final double? latitude;
  final double? longitude;

  const DeliveryAddress({
    this.id = '',
    required this.label,
    required this.recipientName,
    required this.phoneNumber,
    required this.area,
    required this.fullAddress,
    required this.deliveryNote,
    this.addressType = 'Rumah',
    this.isDefault = true,
    this.latitude,
    this.longitude,
  });

  DeliveryAddress copyWith({
    String? id,
    String? label,
    String? recipientName,
    String? phoneNumber,
    String? area,
    String? fullAddress,
    String? deliveryNote,
    String? addressType,
    bool? isDefault,
    double? latitude,
    double? longitude,
  }) {
    return DeliveryAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      recipientName: recipientName ?? this.recipientName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      area: area ?? this.area,
      fullAddress: fullAddress ?? this.fullAddress,
      deliveryNote: deliveryNote ?? this.deliveryNote,
      addressType: addressType ?? this.addressType,
      isDefault: isDefault ?? this.isDefault,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'recipientName': recipientName,
    'phoneNumber': phoneNumber,
    'area': area,
    'fullAddress': fullAddress,
    'deliveryNote': deliveryNote,
    'addressType': addressType,
    'isDefault': isDefault,
    'latitude': latitude,
    'longitude': longitude,
  };

  Map<String, dynamic> toBackendPayload() => {
    if (id.isNotEmpty && !id.startsWith('addr_')) 'id': id,
    'label': label,
    'recipient_name': recipientName,
    'phone': phoneNumber,
    'address': fullAddress,
    'detail': deliveryNote,
    'area': area,
    'address_type': addressType,
    'latitude': latitude,
    'longitude': longitude,
    'is_default': isDefault,
  };

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) {
    final rawDefault = json['isDefault'] ?? json['is_default'];
    final isDef =
        rawDefault == true ||
        rawDefault == 1 ||
        rawDefault?.toString() == '1' ||
        rawDefault?.toString().toLowerCase() == 'true';
    return DeliveryAddress(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? json['address_type'] ?? json['addressType'] ?? 'Alamat').toString(),
      recipientName:
          (json['recipientName'] ?? json['recipient_name'] ?? '').toString(),
      phoneNumber: (json['phoneNumber'] ?? json['phone'] ?? '').toString(),
      area: (json['area'] ?? '').toString(),
      fullAddress: (json['fullAddress'] ?? json['address'] ?? '').toString(),
      deliveryNote:
          (json['deliveryNote'] ?? json['detail'] ?? '').toString(),
      addressType:
          (json['addressType'] ?? json['address_type'] ?? 'Rumah').toString(),
      isDefault: isDef,
      latitude: json['latitude'] is num
          ? (json['latitude'] as num).toDouble()
          : double.tryParse('${json['latitude']}'),
      longitude: json['longitude'] is num
          ? (json['longitude'] as num).toDouble()
          : double.tryParse('${json['longitude']}'),
    );
  }
}

class PaymentOption {
  final String id;
  final String name;
  final String subtitle;
  final String? badge;
  final IconData icon;
  final bool isEnabled;

  const PaymentOption({
    required this.id,
    required this.name,
    required this.subtitle,
    this.badge,
    required this.icon,
    this.isEnabled = true,
  });
}

class CateringDayItem {
  final String dayShort;
  final String subtitle;

  const CateringDayItem({required this.dayShort, required this.subtitle});
}

class NutriMealMenuController extends ChangeNotifier {
  final MealRepository _mealRepository = MealRepository();
  final PreferencesService _prefsService = PreferencesService.instance;

  StreamSubscription<List<MenuItem>>? _mealsSubscription;

  NutriMealMenuController() {
    _initDefaultCart();
    _initLocalPreferencesAndDriftStream();
  }

  // -----------------------------------------------------------------------
  // Offline-First & Storage State
  // -----------------------------------------------------------------------
  bool _isLoadingMenu = false;
  bool _menuLoadedFromApi = false;

  /// Helper untuk menambahkan kategori baru dari menu
  void _syncDynamicCategories(List<MenuItem> items) {
    final serverCategories = items.map((m) => m.category).toSet().toList();
    for (final cat in serverCategories) {
      if (!_dynamicCategories.contains(cat)) {
        _dynamicCategories.add(cat);
      }
    }
  }

  /// Inisialisasi:
  /// 1. Muat preferensi dari SharedPreferences (Requirement 2.a)
  /// 2. Muat cache awal dari Drift DB jika ada (Offline-First)
  /// 3. Pasang Stream Reaktif (.watch() pada Drift) (Requirement 1.d)
  /// 4. Fetch pembaruan dari backend API dan simpan atomik via Transaction (Requirement 1.b & 1.e)
  Future<void> _initLocalPreferencesAndDriftStream() async {
    // 1. Ambil preferensi filter kategori dari shared_preferences (Requirement 2.a)
    try {
      final savedCategory = await _prefsService.getSelectedFilterCategory();
      if (savedCategory != null && savedCategory.isNotEmpty) {
        _selectedCategory = savedCategory;
      }
    } catch (e) {
      debugPrint('[MenuController] Error reading SharedPreferences: $e');
    }

    // 2. Ambil cache awal dari Drift SQLite database
    try {
      final localMeals = await _mealRepository.getLocalMeals();
      if (localMeals.isNotEmpty) {
        _menuItems
          ..clear()
          ..addAll(localMeals);
        _syncDynamicCategories(localMeals);
        _syncCartItemsAvailability();
        _menuLoadedFromApi = true;
        notifyListeners();
        debugPrint(
          '[MenuController] 📦 Berhasil memuat ${localMeals.length} menu dari Drift DB lokal.',
        );
      }
    } catch (e) {
      debugPrint('[MenuController] Error loading local Drift DB: $e');
    }

    // 3. Requirement 1.d: Pasang Stream Reaktif (.watch() pada Drift DB)
    // Lapisan data mengalirkan pembaruan otomatis ke UI segera setelah transaksi penulisan database selesai.
    _mealsSubscription = _mealRepository.watchMeals().listen((meals) {
      if (meals.isNotEmpty) {
        _menuItems
          ..clear()
          ..addAll(meals);
        _syncDynamicCategories(meals);
        _syncCartItemsAvailability();
        _menuLoadedFromApi = true;
        notifyListeners();
        debugPrint(
          '[MenuController] 🔄 Drift Stream .watch() memicu pembaruan UI: ${meals.length} menu.',
        );
      }
    });

    // 4. Fetch dari backend & simpan secara atomik ke Drift DB
    await fetchMenusFromApi();
  }

  /// Fetch daftar menu dari GET /api/meals
  /// Data disimpan ke Drift database menggunakan Database Transaction secara atomik.
  Future<void> fetchMenusFromApi() async {
    if (_isLoadingMenu) return;
    _isLoadingMenu = true;
    notifyListeners();

    try {
      await _mealRepository.fetchAndCacheMeals();
    } catch (e) {
      debugPrint('[MenuController] Error fetchMenusFromApi: $e');
    } finally {
      _isLoadingMenu = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _mealsSubscription?.cancel();
    super.dispose();
  }

  int _unreadNotificationCount = 0;
  int get unreadNotificationCount => _unreadNotificationCount;

  void setUnreadNotificationCount(int count) {
    final safe = count < 0 ? 0 : count;
    if (_unreadNotificationCount == safe) return;
    _unreadNotificationCount = safe;
    notifyListeners();
  }

  Future<void> syncNewVoucherNotifications(String? customerId) async {
    final accountKey = (customerId ?? '').trim().isNotEmpty
        ? customerId!.trim()
        : 'guest';
    try {
      final vouchers = await ApiService.instance.fetchVouchers();
      final activeVouchers = vouchers.where((v) {
        final active = v['is_active'];
        return active == 1 ||
            active == true ||
            active?.toString() == '1' ||
            active?.toString().toLowerCase() == 'true';
      }).toList();
      if (activeVouchers.isEmpty) return;

      final notifiedCodes = (await _prefsService
              .getNotifiedVoucherCodesForAccount(accountKey))
          .toSet();
      List<Map<String, dynamic>> remoteNotifs = [];
      try {
        remoteNotifs = await ApiService.instance.fetchNotifications(
          customerId ?? '',
        );
      } catch (_) {}

      bool updated = false;
      for (final v in activeVouchers) {
        final code = (v['code'] ?? '').toString().trim().toUpperCase();
        if (code.isEmpty || notifiedCodes.contains(code)) continue;

        final alreadyInRemote = remoteNotifs.any((n) {
          final text = '${n['title'] ?? ''} ${n['body'] ?? ''}'.toUpperCase();
          return text.contains(code);
        });
        if (alreadyInRemote) {
          notifiedCodes.add(code);
          updated = true;
          continue;
        }

        final title = (v['title'] ?? 'Promo Spesial NutriMeal').toString();
        await NotificationService.instance.addOrderNotification(
          title: 'Voucher Baru: $title',
          body: 'Gunakan kode $code untuk mendapatkan potongan spesial di NutriMeal!',
          type: 'promo',
          orderId: 'VOUCHER-$code',
          packageName: title,
          route: '/voucher-promo',
          customerId: customerId,
        );
        notifiedCodes.add(code);
        updated = true;
      }

      if (updated) {
        await _prefsService.saveNotifiedVoucherCodesForAccount(
          accountKey,
          notifiedCodes.toList(),
        );
      }
    } catch (_) {}
  }

  Future<void> syncCompletedOrderNotifications(String? customerId) async {
    final cleanId = (customerId ?? '').trim();
    if (cleanId.isEmpty) return;

    try {
      final orders = await ApiService.instance.fetchOrders(customerId: cleanId);
      final completedOrders = orders.where((o) {
        final isSub =
            o['is_subscription'] == true ||
            o['is_subscription'] == 1 ||
            (o['package_id'] ?? '').toString().trim().isNotEmpty;
        if (isSub) return false;
        final st = (o['status'] ?? '').toString().trim().toLowerCase();
        return st.contains('selesai') ||
            st.contains('sampai') ||
            st.contains('tiba') ||
            st.contains('completed') ||
            st.contains('delivered');
      }).toList();
      if (completedOrders.isEmpty) return;

      final notifiedCodes = (await _prefsService
              .getNotifiedCompletedOrdersForAccount(cleanId))
          .toSet();
      List<Map<String, dynamic>> remoteNotifs = [];
      try {
        remoteNotifs = await ApiService.instance.fetchNotifications(cleanId);
      } catch (_) {}

      bool updated = false;
      for (final o in completedOrders) {
        final orderCode =
            (o['order_code'] ??
                    o['order_number'] ??
                    o['code'] ??
                    '#ORD-${o['id'] ?? ''}')
                .toString()
                .trim();
        if (orderCode.isEmpty || notifiedCodes.contains(orderCode)) continue;

        final alreadyInRemote = remoteNotifs.any((n) {
          final text = '${n['title'] ?? ''} ${n['body'] ?? ''}'.toLowerCase();
          return text.contains(orderCode.toLowerCase()) &&
              (text.contains('selesai') ||
                  text.contains('sampai') ||
                  text.contains('tiba') ||
                  text.contains('delivered'));
        });
        if (alreadyInRemote) {
          notifiedCodes.add(orderCode);
          updated = true;
          continue;
        }

        String summary = '';
        final items = o['items'];
        if (items is List && items.isNotEmpty) {
          final first = items.first;
          if (first is Map) {
            final name =
                (first['menu_name'] ?? first['name'] ?? '').toString().trim();
            final qty = first['quantity'] ?? first['qty'] ?? 1;
            if (name.isNotEmpty) {
              summary = items.length > 1
                  ? '${qty}x $name dan lainnya'
                  : '${qty}x $name';
            }
          }
        }
        final bodyText = summary.isNotEmpty
            ? 'Pesanan $summary sudah sampai di tujuan. Selamat menikmati hidangan sehat NutriMeal!'
            : 'Pesanan Anda sudah sampai di tujuan. Selamat menikmati hidangan sehat NutriMeal!';

        await NotificationService.instance.addOrderNotification(
          title: 'Pesanan Telah Sampai ($orderCode)',
          body: bodyText,
          type: 'pesanan',
          orderId: orderCode,
          route: '/riwayat-pesanan',
          customerId: cleanId,
        );
        notifiedCodes.add(orderCode);
        updated = true;
      }

      if (updated) {
        await _prefsService.saveNotifiedCompletedOrdersForAccount(
          cleanId,
          notifiedCodes.toList(),
        );
      }
    } catch (_) {}
  }

  Future<void> refreshUnreadNotificationCount(String? customerId) async {
    await Future.wait([
      syncNewVoucherNotifications(customerId),
      syncCompletedOrderNotifications(customerId),
    ]);
    List<Map<String, dynamic>> remoteList = [];
    try {
      remoteList = await ApiService.instance.fetchNotifications(
        customerId ?? '',
      );
    } catch (_) {}

    List<Map<String, dynamic>> savedList = [];
    try {
      final accountKey = (customerId ?? '').trim().isNotEmpty
          ? customerId!.trim()
          : 'guest';
      savedList = await _prefsService.getNotificationsForAccount(accountKey);
    } catch (_) {}

    final merged = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    for (final item in [...savedList, ...remoteList]) {
      final key =
          '${item['id'] ?? ''}_${item['order_id'] ?? ''}_${item['title'] ?? ''}';
      if (seenIds.add(key)) {
        merged.add(Map<String, dynamic>.from(item));
      }
    }

    final count = merged
        .where((n) => n['is_read'] != true && n['is_read'] != 1)
        .length;
    setUnreadNotificationCount(count);
  }

  // Navigation State
  void setBottomNavIndex(int index) {
    notifyListeners();
  }

  // Selected Catering Day (Senin s/d Jumat — otomatis mengikuti hari real-time WIB)
  static int defaultActiveWeekdayIndex({DateTime? now}) {
    final wib = (now ?? DateTime.now().toUtc()).add(const Duration(hours: 7));
    if (wib.weekday >= 1 && wib.weekday <= 5) {
      return wib.weekday - 1;
    }
    return 0;
  }

  int _selectedCateringDayIndex = defaultActiveWeekdayIndex();
  int get selectedCateringDayIndex => _selectedCateringDayIndex;

  /// Daftar jadwal katering Senin s/d Jumat (5 hari) dengan tanggal kalender REAL-TIME
  /// dan menu yang sinkron 100% antara Beranda dan Jadwal Screen.
  List<DaySchedule> get cateringSchedules =>
      buildRealtimeCateringSchedules(dynamicMeals: _menuItems);

  final List<CateringDayItem> cateringDays = const [
    CateringDayItem(dayShort: 'SEN', subtitle: 'Hari Ini'),
    CateringDayItem(dayShort: 'SEL', subtitle: 'Menu 2'),
    CateringDayItem(dayShort: 'RAB', subtitle: 'Menu 3'),
    CateringDayItem(dayShort: 'KAM', subtitle: 'Menu 4'),
    CateringDayItem(dayShort: 'JUM', subtitle: 'Menu 5'),
  ];

  void selectCateringDay(int index) {
    _selectedCateringDayIndex = index;
    notifyListeners();
  }

  // Selected Menu Day filter (Senin - Jumat)
  static const List<String> menuWeekDays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
  ];

  static String defaultActiveWeekday({DateTime? now}) {
    final dt = now ?? DateTime.now();
    if (dt.weekday >= 1 && dt.weekday <= 5) {
      return menuWeekDays[dt.weekday - 1];
    }
    return 'Senin';
  }

  final String _selectedMenuDay = defaultActiveWeekday();
  String get selectedMenuDay => _selectedMenuDay;

  final Map<String, List<MenuItem>> _mealsByDay = {};
  bool _isLoadingDayMenu = false;
  bool get isLoadingDayMenu => _isLoadingDayMenu;

  List<MenuItem> getMealsForScheduleDay(String day) {
    final cached = _mealsByDay[day];
    if (cached != null) {
      return cached;
    }
    return _menuItems.where((m) => m.isScheduledOnDay(day)).toList();
  }

  bool hasFetchedScheduleDay(String day) => _mealsByDay.containsKey(day);

  Future<void> fetchMenusByDay(String day, {bool silent = false}) async {
    if (!menuWeekDays.contains(day)) return;
    if (!silent) {
      _isLoadingDayMenu = true;
      notifyListeners();
    }
    try {
      final fetched = await _mealRepository.fetchMealsByDay(day);
      if (fetched != null) {
        _mealsByDay[day] = fetched;
        _syncDynamicCategories(fetched);
      }
    } catch (e) {
      debugPrint('[MenuController] Error fetchMenusByDay($day): $e');
    } finally {
      if (!silent) {
        _isLoadingDayMenu = false;
      }
      notifyListeners();
    }
  }

  // Selected Category filter
  String _selectedCategory = 'Semua';
  String get selectedCategory => _selectedCategory;

  /// Kategori dinamis — diisi dari data API, diawali dengan kategori default
  final List<String> _dynamicCategories = [
    'Semua',
    'Ayam',
    'Ikan',
    'Daging',
    'Seafood',
    'Roti',
  ];

  List<String> get categories => List.unmodifiable(_dynamicCategories);

  void selectCategory(String category) {
    _selectedCategory = category;
    // Requirement 2.a: Simpan preferensi filter non-sensitif ke SharedPreferences
    _prefsService.setSelectedFilterCategory(category);
    notifyListeners();
  }

  // Search Filter
  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  // All Menu Items Dataset
  // Tidak menggunakan const agar bisa diisi ulang dari API
  final List<MenuItem> _menuItems = [
    // item-1 (keep as first item for widget test compatibility: 'GRILLED CHICKEN')
    const MenuItem(
      id: 'item-1',
      name: 'Grilled Chicken',
      category: 'Ayam',
      calories: 450,
      price: 20000,
      discountPercent: 20,
      imageUrl:
          'https://images.unsplash.com/photo-1598515214211-89d3c73ae83b?q=80&w=800&auto=format&fit=crop',
      description:
          'Juicy Grilled Chicken, Grilled potato, Fresh Broccoli, seasoning parmesan Cheese',
      tags: [
        'Dada Ayam Panggang',
        'Brokoli Kukus',
        'Parmesan Cheese',
        'Wortel Serut',
        'Dressing Wijen',
      ],
      schedule: 'Setiap Hari Senin',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 520,
        protein: '35gram',
        fat: '12gram',
        carbs: '55gram',
      ),
    ),
    // Cheesy Chicken from screenshot
    const MenuItem(
      id: 'item-cheesy',
      name: 'Cheesy Chicken',
      category: 'Ayam',
      calories: 520,
      price: 68000,
      imageUrl:
          'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?q=80&w=800&auto=format&fit=crop',
      description: '520 kkal • Cheese, Chicken Grill.',
      tags: ['Dada Ayam Panggang', 'Keju Mozzarella', 'Brokoli', 'Baby Potato'],
      schedule: 'Setiap Hari Senin',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 520,
        protein: '38gram',
        fat: '14gram',
        carbs: '45gram',
      ),
    ),
    // Chicken Kare from screenshot
    const MenuItem(
      id: 'item-kare',
      name: 'Chicken Kare',
      category: 'Ayam',
      calories: 140,
      price: 25000,
      imageUrl:
          'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?q=80&w=800&auto=format&fit=crop',
      description: '140 kkal • Chicken Katsu, Kare',
      tags: ['Chicken Katsu', 'Kare Jepang', 'Nasi Merah', 'Wortel & Kentang'],
      schedule: 'Setiap Hari Selasa',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 140,
        protein: '35gram',
        fat: '20gram',
        carbs: '65gram',
      ),
    ),
    const MenuItem(
      id: 'item-2',
      name: 'Pepes Tongkol',
      category: 'Ikan',
      calories: 380,
      price: 45000,
      imageUrl:
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?q=80&w=800&auto=format&fit=crop',
      description:
          'Pepes ikan tongkol bumbu rempah kuning kaya antioksidan dan omega-3 disajikan hangat.',
      tags: [
        'Ikan Tongkol Segar',
        'Kemangi',
        'Kunyit',
        'Cabai Merah',
        'Nasi Merah',
      ],
      schedule: 'Setiap Hari Selasa',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 380,
        protein: '38gram',
        fat: '10gram',
        carbs: '30gram',
      ),
    ),
    const MenuItem(
      id: 'item-3',
      name: 'Ayam Bakar Madu',
      category: 'Ayam',
      calories: 450,
      price: 35000,
      imageUrl:
          'https://images.unsplash.com/photo-1598515214211-89d3c73ae83b?q=80&w=800&auto=format&fit=crop',
      description:
          'Ayam bakar madu gurih manis dipanggang sempurna dengan bumbu rempah alami.',
      tags: ['Dada Ayam Bakar', 'Madu Alami', 'Bumbu Rempah', 'Lalapan Segar'],
      schedule: 'Setiap Hari Rabu',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 450,
        protein: '35gram',
        fat: '12gram',
        carbs: '28gram',
      ),
    ),
    const MenuItem(
      id: 'item-4',
      name: 'Beef Brokoli',
      category: 'Daging',
      calories: 450,
      price: 35000,
      imageUrl:
          'https://images.unsplash.com/photo-1544025162-d76694265947?q=80&w=800&auto=format&fit=crop',
      description:
          'Tumis potongan daging sapi empuk dipadu dengan kuntum brokoli segar bernutrisi tinggi.',
      tags: [
        'Daging Sapi Lean',
        'Brokoli Segar',
        'Bawang Putih',
        'Saus Tiram Rendah Garam',
      ],
      schedule: 'Setiap Hari Kamis',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 450,
        protein: '38gram',
        fat: '14gram',
        carbs: '22gram',
      ),
    ),
    const MenuItem(
      id: 'item-5',
      name: 'Salad Ayam',
      category: 'Ayam',
      calories: 450,
      price: 35000,
      imageUrl:
          'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?q=80&w=800&auto=format&fit=crop',
      description:
          'Fresh green salad dengan dada ayam panggang, selada renyah, tomat ceri, dan dressing zaitun.',
      tags: [
        'Dada Ayam',
        'Romaine Lettuce',
        'Paprika Kuning',
        'Dressing Zaitun',
      ],
      schedule: 'Setiap Hari Jumat',
      deliveryTime: '12:00 - 13:00 WIB',
      nutrition: NutritionInfo(
        calories: 450,
        protein: '34gram',
        fat: '11gram',
        carbs: '24gram',
      ),
    ),
    const MenuItem(
      id: 'item-6',
      name: 'Ayam Bakar Bali',
      category: 'Ayam',
      calories: 450,
      price: 35000,
      imageUrl:
          'https://images.unsplash.com/photo-1598515214211-89d3c73ae83b?q=80&w=800&auto=format&fit=crop',
      description:
          'Ayam panggang dengan bumbu khas Bali autentik, harum rempah, dan sambal matah segar.',
      tags: ['Ayam Bakar', 'Bumbu Bali', 'Mentimun', 'Kemangi'],
      schedule: 'Setiap Hari',
      deliveryTime: '18:00 - 19:00 WIB',
      nutrition: NutritionInfo(
        calories: 450,
        protein: '36gram',
        fat: '13gram',
        carbs: '25gram',
      ),
    ),
  ];

  List<MenuItem> get allMenuItems => _menuItems;
  List<MenuItem> get allMeals => _menuItems;

  List<MenuItem> get popularMenuItems {
    if (_menuItems.isEmpty) return [];
    final available = _menuItems.where((i) => i.canOrderNow).toList();
    if (available.isEmpty) return [];
    final hasOrderCounts = available.any((i) => i.orderCount > 0);
    if (_menuLoadedFromApi || hasOrderCounts) {
      // Urutkan berdasarkan jumlah pesanan terbanyak (orderCount terbesar)
      final indexed = available.asMap().entries.toList()
        ..sort((a, b) {
          final cmp = b.value.orderCount.compareTo(a.value.orderCount);
          return cmp != 0 ? cmp : a.key.compareTo(b.key);
        });
      return indexed.map((e) => e.value).take(4).toList();
    }
    // Fallback ke item hard-coded saat offline & belum ada orderCount
    MenuItem safeAt(int idx) => available[idx.clamp(0, available.length - 1)];
    return [
      available.firstWhere((i) => i.id == 'item-3', orElse: () => safeAt(0)),
      available.firstWhere((i) => i.id == 'item-4', orElse: () => safeAt(1)),
      available.firstWhere((i) => i.id == 'item-5', orElse: () => safeAt(2)),
      available.firstWhere((i) => i.id == 'item-6', orElse: () => safeAt(3)),
    ];
  }

  List<MenuItem> get filteredMenuItems {
    return _menuItems.where((item) {
      final matchesCategory =
          _selectedCategory == 'Semua' ||
          item.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchesQuery =
          _searchQuery.isEmpty ||
          item.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.description.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesQuery;
    }).toList();
  }

  // Selected Detail Item
  MenuItem? _selectedMenuItem;
  MenuItem get selectedMenuItem => _selectedMenuItem ?? _menuItems[0];

  void selectMenuItem(MenuItem item) {
    _selectedMenuItem = item;
    notifyListeners();
  }

  // Selected Subscription Package (for Checkout from Langganan Katalog)
  Map<String, dynamic>? _selectedSubscriptionPackage;
  Map<String, dynamic>? get selectedSubscriptionPackage =>
      _selectedSubscriptionPackage;

  // Active Subscription State (real-time per akun)
  Map<String, dynamic>? _activeSubscription;
  Map<String, dynamic>? get activeSubscription => _activeSubscription;
  bool get hasActiveSubscription => _activeSubscription != null;

  void setActiveSubscription(Map<String, dynamic>? sub) {
    _activeSubscription = (sub != null && sub.isNotEmpty) ? sub : null;
    notifyListeners();
  }

  Future<void> refreshActiveSubscription(String? customerId) async {
    final cleanId = (customerId ?? '').trim();
    if (cleanId.isEmpty) {
      if (_activeSubscription != null) {
        _activeSubscription = null;
        notifyListeners();
      }
      return;
    }
    try {
      final list = await ApiService.instance.fetchSubscriptions(cleanId);
      final found = list.firstWhere(
        (s) => (s['status'] ?? '').toString() != 'Selesai',
        orElse: () => {},
      );
      _activeSubscription = found.isNotEmpty ? found : null;
      notifyListeners();
    } catch (_) {}
  }

  void setSelectedSubscriptionPackage(Map<String, dynamic>? package) {
    _selectedSubscriptionPackage = package;
    notifyListeners();
  }

  void clearSubscriptionPackage() {
    _selectedSubscriptionPackage = null;
    notifyListeners();
  }

  // Cart State — akun baru harus kosongan
  final List<CartItem> _cartItems = [];

  void _initDefaultCart() {
    _cartItems.clear();
  }

  List<CartItem> get cartItems => List.unmodifiable(_cartItems);

  List<CartItem> get unavailableCartItems =>
      _cartItems.where((c) => !c.item.canOrderNow).toList();

  bool get hasUnavailableCartItems => unavailableCartItems.isNotEmpty;

  void _syncCartItemsAvailability() {
    if (_cartItems.isEmpty || _menuItems.isEmpty) return;
    final byId = {for (final m in _menuItems) m.id: m};
    bool changed = false;
    for (int i = 0; i < _cartItems.length; i++) {
      final current = _cartItems[i];
      final refreshed = byId[current.item.id];
      if (refreshed != null) {
        _cartItems[i] = CartItem(
          item: refreshed,
          quantity: current.quantity,
          note: current.note,
        );
        changed = true;
      }
    }
    if (changed) _persistCart();
  }

  int get cartItemCount => _cartItems.fold(0, (sum, i) => sum + i.quantity);

  void addToCart(MenuItem item, {int quantity = 1}) {
    final index = _cartItems.indexWhere((c) => c.item.id == item.id);
    if (index >= 0) {
      _cartItems[index].quantity += quantity;
    } else {
      _cartItems.add(CartItem(item: item, quantity: quantity));
    }
    _persistCart();
    notifyListeners();
  }

  /// Memasukkan seluruh paket rekomendasi NutriMeal AI Planner ke keranjang
  void addAiPlannedPackageToCart(AiPlannedPackage package) {
    for (final item in package.items) {
      if (item.quantity > 0) {
        final existing =
            _menuItems.where((m) => m.id == item.meal.id).firstOrNull ??
            item.meal;
        if (existing.canOrderNow) {
          final index = _cartItems.indexWhere((c) => c.item.id == existing.id);
          if (index >= 0) {
            _cartItems[index].quantity += item.quantity;
          } else {
            _cartItems.add(CartItem(item: existing, quantity: item.quantity));
          }
        }
      }
    }
    _persistCart();
    notifyListeners();
  }

  void incrementCartItem(String itemId) {
    final index = _cartItems.indexWhere((c) => c.item.id == itemId);
    if (index >= 0) {
      _cartItems[index].quantity++;
      _persistCart();
      notifyListeners();
    }
  }

  void decrementCartItem(String itemId) {
    final index = _cartItems.indexWhere((c) => c.item.id == itemId);
    if (index >= 0) {
      if (_cartItems[index].quantity > 1) {
        _cartItems[index].quantity--;
      } else {
        _cartItems.removeAt(index);
      }
      _persistCart();
      notifyListeners();
    }
  }

  void removeCartItem(String itemId) {
    _cartItems.removeWhere((c) => c.item.id == itemId);
    _persistCart();
    notifyListeners();
  }

  void clearCart() {
    _cartItems.clear();
    _shippingVoucherCode = null;
    _shippingVoucherDiscount = 0;
    _menuVoucherCode = null;
    _menuVoucherDiscount = 0;
    _persistCart();
    notifyListeners();
  }

  void _persistCart() {
    final key = _activeAccountKey;
    if (key == null || key.isEmpty) return;
    final serialized = _cartItems
        .map(
          (c) => <String, dynamic>{
            'item': c.item.toJson(),
            'quantity': c.quantity,
            if (c.note != null) 'note': c.note,
          },
        )
        .toList();
    _prefsService.saveCartForAccount(key, serialized).catchError((_) {});
  }

  // Lokasi Dapur / Origin Pengiriman: Fakultas Vokasi Universitas Brawijaya Dieng
  static const double kitchenLatitude = -7.9718;
  static const double kitchenLongitude = 112.5963;
  static const int shippingRatePerKm = 2000;

  double? get deliveryDistanceKm {
    final lat = deliveryAddress.latitude;
    final lng = deliveryAddress.longitude;
    if (lat == null || lng == null) return null;
    return _haversineKm(kitchenLatitude, kitchenLongitude, lat, lng);
  }

  static double _haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371.0; // Radius bumi dalam km
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  // Price Calculations
  int get subtotal => _cartItems.fold(0, (sum, i) => sum + i.totalPrice);

  int get tax => 0;

  int get shippingFee {
    if (_cartItems.isEmpty) return 0;
    final km = deliveryDistanceKm;
    if (km == null) return 10000;
    final calculated = (km * shippingRatePerKm).round();
    return calculated < shippingRatePerKm ? shippingRatePerKm : calculated;
  }

  String? _shippingVoucherCode;
  String? get shippingVoucherCode => _shippingVoucherCode;

  int _shippingVoucherDiscount = 0;
  int get shippingVoucherDiscount => _shippingVoucherDiscount;

  String? _menuVoucherCode;
  String? get menuVoucherCode => _menuVoucherCode;

  int _menuVoucherDiscount = 0;
  int get menuVoucherDiscount => _menuVoucherDiscount;

  String? get voucherCode {
    final codes = <String>[
      if (_shippingVoucherCode != null && _shippingVoucherCode!.isNotEmpty)
        _shippingVoucherCode!,
      if (_menuVoucherCode != null && _menuVoucherCode!.isNotEmpty)
        _menuVoucherCode!,
    ];
    return codes.isEmpty ? null : codes.join(', ');
  }

  int get voucherDiscount => _shippingVoucherDiscount + _menuVoucherDiscount;

  static bool isShippingVoucher(Map<String, dynamic> voucher) {
    final categoryTag =
        (voucher['category_tag'] ?? '').toString().toLowerCase();
    final type = (voucher['discount_type'] ?? '').toString().toLowerCase();
    return categoryTag.contains('ongkir') ||
        categoryTag.contains('shipping') ||
        type == 'free_shipping';
  }

  int _calculateDiscountForVoucher(Map<String, dynamic> voucher) {
    final type = voucher['discount_type']?.toString().toLowerCase();
    final val = int.tryParse('${voucher['discount_value']}') ?? 0;
    final maxDisc = int.tryParse('${voucher['max_discount']}');

    if (type == 'free_shipping' || isShippingVoucher(voucher)) {
      if (type == 'percent') {
        var d = (shippingFee * (val / 100.0)).round();
        if (maxDisc != null && maxDisc > 0 && d > maxDisc) d = maxDisc;
        return d < shippingFee ? d : shippingFee;
      }
      return val > 0 ? (shippingFee < val ? shippingFee : val) : shippingFee;
    } else if (type == 'percent') {
      var d = (subtotal * (val / 100.0)).round();
      if (maxDisc != null && maxDisc > 0 && d > maxDisc) {
        d = maxDisc;
      }
      return d;
    }
    return val;
  }

  bool applySelectedVouchers({
    Map<String, dynamic>? shippingVoucher,
    Map<String, dynamic>? menuVoucher,
  }) {
    if (shippingVoucher != null) {
      final minSpend = int.tryParse('${shippingVoucher['min_spend']}') ?? 0;
      if (subtotal < minSpend) return false;
    }
    if (menuVoucher != null) {
      final minSpend = int.tryParse('${menuVoucher['min_spend']}') ?? 0;
      if (subtotal < minSpend) return false;
    }

    if (shippingVoucher != null) {
      _shippingVoucherCode =
          (shippingVoucher['code'] ?? '').toString().toUpperCase();
      _shippingVoucherDiscount = _calculateDiscountForVoucher(shippingVoucher);
    } else {
      _shippingVoucherCode = null;
      _shippingVoucherDiscount = 0;
    }

    if (menuVoucher != null) {
      _menuVoucherCode = (menuVoucher['code'] ?? '').toString().toUpperCase();
      _menuVoucherDiscount = _calculateDiscountForVoucher(menuVoucher);
    } else {
      _menuVoucherCode = null;
      _menuVoucherDiscount = 0;
    }

    notifyListeners();
    return true;
  }

  void removeVoucher() {
    _shippingVoucherCode = null;
    _shippingVoucherDiscount = 0;
    _menuVoucherCode = null;
    _menuVoucherDiscount = 0;
    notifyListeners();
  }

  String _selectedDeliveryBatch = 'Pagi/Siang';
  String get selectedDeliveryBatch => _selectedDeliveryBatch;

  String _selectedDeliverySchedule = '12:00 - 13:00 WIB';
  String get selectedDeliverySchedule => _selectedDeliverySchedule;

  void selectDeliverySlot({required String batch, String? schedule}) {
    final normalized = CheckoutSlot.normalizeBatch(batch);
    final resolvedSchedule = (schedule != null && schedule.trim().isNotEmpty)
        ? schedule.trim()
        : (normalized == 'Sore/Malam'
              ? '18:00 - 19:00 WIB'
              : '12:00 - 13:00 WIB');
    if (_selectedDeliveryBatch == normalized &&
        _selectedDeliverySchedule == resolvedSchedule) {
      return;
    }
    _selectedDeliveryBatch = normalized;
    _selectedDeliverySchedule = resolvedSchedule;
    notifyListeners();
  }

  void syncSelectedDeliverySlot(CheckoutSlotsResponse response) {
    final current = response.findByBatch(_selectedDeliveryBatch);
    if (current != null && current.isOpen) {
      if (_selectedDeliverySchedule != current.deliverySchedule) {
        _selectedDeliverySchedule = current.deliverySchedule;
        notifyListeners();
      }
      return;
    }
    final openSlot = response.firstOpenSlot;
    if (openSlot != null) {
      selectDeliverySlot(
        batch: openSlot.batch,
        schedule: openSlot.deliverySchedule,
      );
    }
  }

  int get grandTotal {
    if (_cartItems.isEmpty) return 0;
    final total = subtotal + shippingFee - voucherDiscount;
    return total > 0 ? total : 0;
  }

  // Delivery Address State & Saved Addresses — dipulihkan per akun dari PreferencesService
  final List<DeliveryAddress> _savedAddresses = [];
  DeliveryAddress? _customDeliveryAddress;
  String? _activeAccountKey;
  bool _hasSyncedAccountData = false;

  List<DeliveryAddress> get savedAddresses =>
      List.unmodifiable(_savedAddresses);

  bool get hasValidDeliveryAddress {
    if (_customDeliveryAddress != null &&
        _customDeliveryAddress!.fullAddress.trim().isNotEmpty &&
        !_customDeliveryAddress!.fullAddress.contains('Belum ada alamat')) {
      return true;
    }
    return _savedAddresses.any(
      (a) =>
          a.fullAddress.trim().isNotEmpty &&
          !a.fullAddress.contains('Belum ada alamat'),
    );
  }

  DeliveryAddress get deliveryAddress {
    if (_customDeliveryAddress != null) return _customDeliveryAddress!;
    if (_savedAddresses.isNotEmpty) {
      return _savedAddresses.firstWhere(
        (a) => a.isDefault,
        orElse: () => _savedAddresses.first,
      );
    }
    return const DeliveryAddress(
      id: '',
      label: 'Alamat Utama',
      recipientName: 'Customer',
      phoneNumber: '',
      area: '',
      fullAddress: 'Belum ada alamat pengiriman. Silakan tambah alamat Anda.',
      deliveryNote: '',
      addressType: 'Rumah',
      isDefault: true,
    );
  }

  void resetAllUserData() {
    // Hanya bersihkan state in-memory untuk sesi logout;
    // alamat & notifikasi yang sudah disimpan per akun tetap dipertahankan di storage.
    _cartItems.clear();
    _savedAddresses.clear();
    _customDeliveryAddress = null;
    _activeAccountKey = null;
    _hasSyncedAccountData = false;
    _selectedSubscriptionPackage = null;
    _activeSubscription = null;
    _activePendingPayment = null;
    _cachedIdempotencyKey = null;
    _cachedIdempotencyFingerprint = null;
    _prefsService.clearCheckoutIdempotencyState().catchError((_) {});
    _shippingVoucherCode = null;
    _shippingVoucherDiscount = 0;
    _menuVoucherCode = null;
    _menuVoucherDiscount = 0;
    _searchQuery = '';
    _selectedCategory = 'Semua';
    _selectedCateringDayIndex = defaultActiveWeekdayIndex();
    notifyListeners();
  }

  Future<void> syncAccountData(
    String? accountKey, {
    String? fallbackAddress,
    String? fallbackName,
    String? fallbackPhone,
  }) async {
    final normalized = (accountKey ?? '').trim();
    if (normalized.isEmpty) return;
    if (_activeAccountKey == normalized && _hasSyncedAccountData) return;
    _activeAccountKey = normalized;
    _hasSyncedAccountData = true;

    // Pulihkan keranjang tersimpan milik akun (tidak hilang saat logout/login ulang)
    final savedCartRaw = await _prefsService.getCartForAccount(normalized);
    if (savedCartRaw.isNotEmpty) {
      final byId = {for (final m in _menuItems) m.id: m};
      final restored = <CartItem>[];
      for (final entry in savedCartRaw) {
        final rawItem = entry['item'];
        if (rawItem is! Map) continue;
        final parsedItem = MenuItem.fromJson(Map<String, dynamic>.from(rawItem));
        final qty = int.tryParse('${entry['quantity']}') ?? 1;
        if (qty <= 0) continue;
        final liveItem = byId[parsedItem.id] ?? parsedItem;
        restored.add(
          CartItem(
            item: liveItem,
            quantity: qty,
            note: entry['note']?.toString(),
          ),
        );
      }
      if (restored.isNotEmpty) {
        if (_cartItems.isEmpty) {
          _cartItems.addAll(restored);
        } else {
          // Gabungkan item in-memory (mis. baru ditambahkan sebelum sync selesai) tanpa duplikasi
          for (final r in restored) {
            final idx = _cartItems.indexWhere((c) => c.item.id == r.item.id);
            if (idx < 0) {
              _cartItems.add(r);
            }
          }
          _persistCart();
        }
      }
    } else if (_cartItems.isNotEmpty) {
      _persistCart();
    }

    final rawList = await _prefsService.getAddressesForAccount(normalized);
    _savedAddresses.clear();
    if (rawList.isNotEmpty) {
      _savedAddresses.addAll(rawList.map(DeliveryAddress.fromJson));
      _customDeliveryAddress = _savedAddresses.firstWhere(
        (a) => a.isDefault,
        orElse: () => _savedAddresses.first,
      );
    } else if (fallbackAddress != null &&
        fallbackAddress.trim().isNotEmpty &&
        !fallbackAddress.contains('Belum ada alamat')) {
      final seeded = DeliveryAddress(
        id: 'addr_default',
        label: 'Alamat Utama',
        recipientName: (fallbackName ?? '').trim().isNotEmpty
            ? fallbackName!.trim()
            : 'Pelanggan NutriMeal',
        phoneNumber: (fallbackPhone ?? '').trim(),
        area: '',
        fullAddress: fallbackAddress.trim(),
        deliveryNote: '',
        addressType: 'Rumah',
        isDefault: true,
      );
      _savedAddresses.add(seeded);
      _customDeliveryAddress = seeded;
      await _persistAddresses();
    } else {
      _customDeliveryAddress = null;
    }
    notifyListeners();
  }

  Future<void> syncAddressesFromBackend(
    String? customerId, {
    String? authToken,
  }) async {
    final cleanId = (customerId ?? '').trim();
    if (cleanId.isEmpty) return;
    try {
      final remoteList = await ApiService.instance.fetchCustomerAddresses(
        cleanId,
        authToken: authToken,
      );
      if (remoteList.isNotEmpty) {
        final parsed = remoteList.map(DeliveryAddress.fromJson).toList();
        _savedAddresses
          ..clear()
          ..addAll(parsed);
        _customDeliveryAddress = _savedAddresses.firstWhere(
          (a) => a.isDefault,
          orElse: () => _savedAddresses.first,
        );
        await _persistAddresses();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<DeliveryAddress> ensureAddressHasCoordinates(
    DeliveryAddress address, {
    String? customerId,
    String? authToken,
  }) async {
    if (address.latitude != null && address.longitude != null) {
      return address;
    }
    final coords = await ApiService.instance.geocodeAddressText(
      address.fullAddress,
    );
    if (coords == null) return address;

    final updated = address.copyWith(
      latitude: coords.latitude,
      longitude: coords.longitude,
    );
    updateSavedAddress(updated);
    if (customerId != null && customerId.trim().isNotEmpty) {
      await ApiService.instance.saveCustomerAddress(
        customerId.trim(),
        updated.toBackendPayload(),
        authToken: authToken,
      );
    }
    return updated;
  }

  Future<void> _persistAddresses() async {
    final key = _activeAccountKey;
    if (key == null || key.isEmpty) return;
    await _prefsService.saveAddressesForAccount(
      key,
      _savedAddresses.map((e) => e.toJson()).toList(),
    );
  }

  void selectDeliveryAddress(DeliveryAddress address) {
    _customDeliveryAddress = address;
    _persistAddresses().catchError((_) {});
    notifyListeners();
  }

  void addSavedAddress(DeliveryAddress address) {
    if (_savedAddresses.length >= 5) return;
    if (address.isDefault) {
      for (int i = 0; i < _savedAddresses.length; i++) {
        _savedAddresses[i] = _savedAddresses[i].copyWith(isDefault: false);
      }
      _customDeliveryAddress = address;
    }
    _savedAddresses.add(address);
    _persistAddresses().catchError((_) {});
    notifyListeners();
  }

  void updateSavedAddress(DeliveryAddress address) {
    final index = _savedAddresses.indexWhere((a) => a.id == address.id);
    if (index != -1) {
      if (address.isDefault) {
        for (int i = 0; i < _savedAddresses.length; i++) {
          if (i != index) {
            _savedAddresses[i] = _savedAddresses[i].copyWith(isDefault: false);
          }
        }
        _customDeliveryAddress = address;
      } else if (_customDeliveryAddress?.id == address.id) {
        _customDeliveryAddress = address;
      }
      _savedAddresses[index] = address;
      _persistAddresses().catchError((_) {});
      notifyListeners();
    }
  }

  void removeSavedAddress(String id) {
    _savedAddresses.removeWhere((a) => a.id == id);
    if (_customDeliveryAddress?.id == id && _savedAddresses.isNotEmpty) {
      _customDeliveryAddress = _savedAddresses.first;
    } else if (_savedAddresses.isEmpty) {
      _customDeliveryAddress = null;
    }
    _persistAddresses().catchError((_) {});
    notifyListeners();
  }

  static const Uuid _uuid = Uuid();

  // Active Pending QRIS Payment & Idempotency State
  QrisPayment? _activePendingPayment;
  QrisPayment? get activePendingPayment => _activePendingPayment;
  String? _cachedIdempotencyKey;
  String? _cachedIdempotencyFingerprint;

  String computeCartSignature({String? packageId}) {
    if (packageId != null && packageId.isNotEmpty) {
      return 'pkg:$packageId|v:${voucherCode ?? ''}';
    }
    final parts = _cartItems.map((c) => '${c.item.id}:${c.quantity}').toList()
      ..sort();
    return 'cart:${parts.join(',')}|v:${voucherCode ?? ''}|b:$_selectedDeliveryBatch';
  }

  String computeCheckoutFingerprint({
    required String customerId,
    String? packageId,
    required String phone,
    required String address,
  }) {
    final baseSig = computeCartSignature(packageId: packageId);
    return '$baseSig|cust:${customerId.trim()}|ph:${phone.trim()}|addr:${address.trim()}';
  }

  Future<String> getOrCreateIdempotencyKey({
    required String customerId,
    String? packageId,
    required String phone,
    required String address,
  }) async {
    final fingerprint = computeCheckoutFingerprint(
      customerId: customerId,
      packageId: packageId,
      phone: phone,
      address: address,
    );

    if (_cachedIdempotencyKey != null &&
        _cachedIdempotencyFingerprint == fingerprint) {
      return _cachedIdempotencyKey!;
    }

    try {
      final saved = await _prefsService.getCheckoutIdempotencyState();
      if (saved != null &&
          saved.fingerprint == fingerprint &&
          saved.customerId == customerId.trim()) {
        _cachedIdempotencyKey = saved.key;
        _cachedIdempotencyFingerprint = saved.fingerprint;
        return saved.key;
      }
    } catch (_) {}

    final newKey = _uuid.v4();
    _cachedIdempotencyKey = newKey;
    _cachedIdempotencyFingerprint = fingerprint;
    try {
      await _prefsService.saveCheckoutIdempotencyState(
        key: newKey,
        fingerprint: fingerprint,
        customerId: customerId.trim(),
      );
    } catch (_) {}
    return newKey;
  }

  Future<String> rotateIdempotencyKey({
    required String customerId,
    String? packageId,
    required String phone,
    required String address,
  }) async {
    final fingerprint = computeCheckoutFingerprint(
      customerId: customerId,
      packageId: packageId,
      phone: phone,
      address: address,
    );
    final newKey = _uuid.v4();
    _cachedIdempotencyKey = newKey;
    _cachedIdempotencyFingerprint = fingerprint;
    try {
      await _prefsService.saveCheckoutIdempotencyState(
        key: newKey,
        fingerprint: fingerprint,
        customerId: customerId.trim(),
      );
    } catch (_) {}
    return newKey;
  }

  Future<void> clearCheckoutIdempotencyKey() async {
    _cachedIdempotencyKey = null;
    _cachedIdempotencyFingerprint = null;
    try {
      await _prefsService.clearCheckoutIdempotencyState();
    } catch (_) {}
  }

  void setActivePendingPayment(QrisPayment? payment) {
    if (payment != null && !payment.isPending) {
      _activePendingPayment = null;
    } else {
      _activePendingPayment = payment;
    }
    notifyListeners();
  }

  Future<QrisPayment?> refreshActivePendingPayment(
    String? authToken, {
    PaymentService? service,
  }) async {
    if (authToken == null || authToken.trim().isEmpty) {
      _activePendingPayment = null;
      notifyListeners();
      return null;
    }
    try {
      final api = service ?? PaymentService();
      final active = await api.getActivePayment(authToken: authToken);
      _activePendingPayment = (active != null && active.isPending)
          ? active
          : null;
      return _activePendingPayment;
    } catch (_) {
      return _activePendingPayment;
    } finally {
      notifyListeners();
    }
  }

  // Payment Options & Selected Payment
  String _selectedPaymentId = 'qris';
  String get selectedPaymentId => _selectedPaymentId;

  final List<PaymentOption> paymentOptions = const [
    PaymentOption(
      id: 'qris',
      name: 'QRIS Instant',
      subtitle: 'GoPay, OVO, Dana, ShopeePay, Mobile Banking',
      badge: 'Aktif',
      icon: Icons.qr_code_2_rounded,
      isEnabled: true,
    ),
  ];

  PaymentOption get selectedPaymentOption {
    return paymentOptions.firstWhere(
      (opt) => opt.id == _selectedPaymentId && opt.isEnabled,
      orElse: () => paymentOptions.firstWhere(
        (opt) => opt.isEnabled,
        orElse: () => paymentOptions[0],
      ),
    );
  }

  void selectPaymentMethod(String id) {
    final matching = paymentOptions.where((opt) => opt.id == id);
    if (matching.isEmpty || !matching.first.isEnabled) return;
    _selectedPaymentId = id;
    notifyListeners();
  }
}
