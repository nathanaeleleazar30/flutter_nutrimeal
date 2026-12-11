import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Service untuk mengelola pengaturan dan data aplikasi kecil non-sensitif.
/// Memenuhi Requirement 2.a: Gunakan package shared_preferences hanya untuk
/// menyimpan data aplikasi yang kecil dan tidak sensitif.
/// Dilarang keras menyimpan token atau kredensial di sini!
class PreferencesService {
  PreferencesService._internal();
  static final PreferencesService instance = PreferencesService._internal();

  static const String _keyThemeMode = 'app_theme_mode';
  static const String _keyIsFirstTime = 'app_is_first_time';
  static const String _keySelectedFilterCategory =
      'app_selected_filter_category';
  static const String _keyLastCacheSyncUtcMillis =
      'app_last_cache_sync_utc_millis';
  static const String _keyNotificationEnabled = 'app_notification_enabled';
  static const String _keyQrisIdempotencyKey = 'qris_checkout_idempotency_key';
  static const String _keyQrisIdempotencyFingerprint =
      'qris_checkout_idempotency_fingerprint';
  static const String _keyQrisIdempotencyCustomerId =
      'qris_checkout_idempotency_customer_id';
  static const String _keyMealAvailabilityMap = 'app_meal_availability_map';
  static const String _keyMealOrderCountMap = 'app_meal_order_count_map';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _safePrefs async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  // --- Theme Mode ---
  Future<String> getThemeMode() async {
    final prefs = await _safePrefs;
    return prefs.getString(_keyThemeMode) ?? 'light';
  }

  Future<void> setThemeMode(String themeMode) async {
    final prefs = await _safePrefs;
    await prefs.setString(_keyThemeMode, themeMode);
  }

  // --- First Time / Onboarding ---
  Future<bool> isFirstTime() async {
    final prefs = await _safePrefs;
    return prefs.getBool(_keyIsFirstTime) ?? true;
  }

  Future<void> setFirstTimeCompleted() async {
    final prefs = await _safePrefs;
    await prefs.setBool(_keyIsFirstTime, false);
  }

  // --- Category Filter Preference ---
  Future<String?> getSelectedFilterCategory() async {
    final prefs = await _safePrefs;
    return prefs.getString(_keySelectedFilterCategory);
  }

  Future<void> setSelectedFilterCategory(String? category) async {
    final prefs = await _safePrefs;
    if (category == null) {
      await prefs.remove(_keySelectedFilterCategory);
    } else {
      await prefs.setString(_keySelectedFilterCategory, category);
    }
  }

  // --- Last Cache Sync (UTC Millis) ---
  Future<int?> getLastCacheSyncUtcMillis() async {
    final prefs = await _safePrefs;
    return prefs.getInt(_keyLastCacheSyncUtcMillis);
  }

  Future<void> setLastCacheSyncUtcMillis(int utcMillis) async {
    final prefs = await _safePrefs;
    await prefs.setInt(_keyLastCacheSyncUtcMillis, utcMillis);
  }

  // --- Notification Toggle ---
  Future<bool> isNotificationEnabled() async {
    final prefs = await _safePrefs;
    return prefs.getBool(_keyNotificationEnabled) ?? true;
  }

  Future<void> setNotificationEnabled(bool enabled) async {
    final prefs = await _safePrefs;
    await prefs.setBool(_keyNotificationEnabled, enabled);
  }

  // --- QRIS Checkout Idempotency State (non-sensitif: hanya UUID v4 & hash sidik keranjang) ---
  Future<({String key, String fingerprint, String customerId})?>
  getCheckoutIdempotencyState() async {
    final prefs = await _safePrefs;
    final key = prefs.getString(_keyQrisIdempotencyKey);
    final fp = prefs.getString(_keyQrisIdempotencyFingerprint);
    final custId = prefs.getString(_keyQrisIdempotencyCustomerId);
    if (key == null || key.isEmpty || fp == null || fp.isEmpty) {
      return null;
    }
    return (key: key, fingerprint: fp, customerId: custId ?? '');
  }

  Future<void> saveCheckoutIdempotencyState({
    required String key,
    required String fingerprint,
    required String customerId,
  }) async {
    final prefs = await _safePrefs;
    await prefs.setString(_keyQrisIdempotencyKey, key);
    await prefs.setString(_keyQrisIdempotencyFingerprint, fingerprint);
    await prefs.setString(_keyQrisIdempotencyCustomerId, customerId);
  }

  Future<void> clearCheckoutIdempotencyState() async {
    final prefs = await _safePrefs;
    await prefs.remove(_keyQrisIdempotencyKey);
    await prefs.remove(_keyQrisIdempotencyFingerprint);
    await prefs.remove(_keyQrisIdempotencyCustomerId);
  }

  // --- Data Akun Persisten (Alamat & Notifikasi per akun, tidak dihapus saat logout) ---
  String _accountSuffix(String accountKey) {
    final normalized = accountKey.trim().toLowerCase();
    return normalized.isEmpty ? 'guest' : normalized;
  }

  Future<void> saveAddressesForAccount(
    String accountKey,
    List<Map<String, dynamic>> addresses,
  ) async {
    final prefs = await _safePrefs;
    await prefs.setString(
      'saved_addresses_${_accountSuffix(accountKey)}',
      jsonEncode(addresses),
    );
  }

  Future<List<Map<String, dynamic>>> getAddressesForAccount(
    String accountKey,
  ) async {
    final prefs = await _safePrefs;
    final raw = prefs.getString(
      'saved_addresses_${_accountSuffix(accountKey)}',
    );
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> saveNotificationsForAccount(
    String accountKey,
    List<Map<String, dynamic>> notifications,
  ) async {
    final prefs = await _safePrefs;
    await prefs.setString(
      'saved_notifications_${_accountSuffix(accountKey)}',
      jsonEncode(notifications),
    );
  }

  Future<List<Map<String, dynamic>>> getNotificationsForAccount(
    String accountKey,
  ) async {
    final prefs = await _safePrefs;
    final raw = prefs.getString(
      'saved_notifications_${_accountSuffix(accountKey)}',
    );
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<List<String>> getNotifiedVoucherCodesForAccount(
    String accountKey,
  ) async {
    final prefs = await _safePrefs;
    return prefs.getStringList(
          'notified_vouchers_${_accountSuffix(accountKey)}',
        ) ??
        [];
  }

  Future<void> saveNotifiedVoucherCodesForAccount(
    String accountKey,
    List<String> codes,
  ) async {
    final prefs = await _safePrefs;
    await prefs.setStringList(
      'notified_vouchers_${_accountSuffix(accountKey)}',
      codes,
    );
  }

  Future<List<String>> getNotifiedCompletedOrdersForAccount(
    String accountKey,
  ) async {
    final prefs = await _safePrefs;
    return prefs.getStringList(
          'notified_completed_orders_${_accountSuffix(accountKey)}',
        ) ??
        [];
  }

  Future<void> saveNotifiedCompletedOrdersForAccount(
    String accountKey,
    List<String> orderCodes,
  ) async {
    final prefs = await _safePrefs;
    await prefs.setStringList(
      'notified_completed_orders_${_accountSuffix(accountKey)}',
      orderCodes,
    );
  }

  Future<void> saveMealAvailabilityMap(
    Map<String, Map<String, dynamic>> availabilityById,
  ) async {
    final prefs = await _safePrefs;
    await prefs.setString(_keyMealAvailabilityMap, jsonEncode(availabilityById));
  }

  Future<Map<String, Map<String, dynamic>>> getMealAvailabilityMap() async {
    final prefs = await _safePrefs;
    final raw = prefs.getString(_keyMealAvailabilityMap);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, Map<String, dynamic>>{};
        for (final entry in decoded.entries) {
          if (entry.value is Map) {
            result[entry.key.toString()] = Map<String, dynamic>.from(
              entry.value as Map,
            );
          }
        }
        return result;
      }
    } catch (_) {}
    return {};
  }

  Future<void> saveCartForAccount(
    String accountKey,
    List<Map<String, dynamic>> cartItems,
  ) async {
    final prefs = await _safePrefs;
    await prefs.setString(
      'saved_cart_${_accountSuffix(accountKey)}',
      jsonEncode(cartItems),
    );
  }

  Future<List<Map<String, dynamic>>> getCartForAccount(
    String accountKey,
  ) async {
    final prefs = await _safePrefs;
    final raw = prefs.getString('saved_cart_${_accountSuffix(accountKey)}');
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> saveMealOrderCountMap(Map<String, int> orderCountById) async {
    final prefs = await _safePrefs;
    await prefs.setString(_keyMealOrderCountMap, jsonEncode(orderCountById));
  }

  Future<Map<String, int>> getMealOrderCountMap() async {
    final prefs = await _safePrefs;
    final raw = prefs.getString(_keyMealOrderCountMap);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, int>{};
        for (final entry in decoded.entries) {
          final parsed = int.tryParse('${entry.value}');
          if (parsed != null) {
            result[entry.key.toString()] = parsed;
          }
        }
        return result;
      }
    } catch (_) {}
    return {};
  }

  // --- Pilihan Menu Harian Langganan (key: 'YYYY-MM-DD_Pagi/Siang' -> mealId) ---
  Future<void> saveSubscriptionMealSelections(
    String subKey,
    Map<String, String> selections,
  ) async {
    final prefs = await _safePrefs;
    final cleanKey = subKey.trim().isEmpty ? 'default' : subKey.trim();
    await prefs.setString(
      'sub_meal_selections_$cleanKey',
      jsonEncode(selections),
    );
  }

  Future<Map<String, String>> getSubscriptionMealSelections(
    String subKey,
  ) async {
    final prefs = await _safePrefs;
    final cleanKey = subKey.trim().isEmpty ? 'default' : subKey.trim();
    final raw = prefs.getString('sub_meal_selections_$cleanKey');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }
    } catch (_) {}
    return {};
  }

  // Clear all non-sensitive preferences
  Future<void> clearAllPreferences() async {
    final prefs = await _safePrefs;
    await prefs.clear();
  }
}
