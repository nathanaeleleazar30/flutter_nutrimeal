import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_config.dart';
import '../data/models/checkout_slot.dart';
import 'notification_service.dart';

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  Map<String, String> _buildHeaders({String? authToken, bool isJson = false}) {
    return {
      if (isJson) 'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (authToken != null && authToken.trim().isNotEmpty)
        'Authorization': 'Bearer ${authToken.trim()}',
    };
  }

  // Helper GET dengan fallback candidate URLs
  Future<Map<String, dynamic>?> _get(
    List<String> candidateUrls, {
    String subPath = '',
    Map<String, String>? queryParams,
    String? authToken,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final headers = _buildHeaders(authToken: authToken);
    for (final baseStr in candidateUrls) {
      try {
        final uri = Uri.parse('$baseStr$subPath').replace(
          queryParameters: queryParams?.isNotEmpty == true ? queryParams : null,
        );
        final response = await http.get(uri, headers: headers).timeout(timeout);
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] GET error on $baseStr$subPath: $e');
        }
      }
    }
    return null;
  }

  // Helper POST dengan fallback candidate URLs
  Future<Map<String, dynamic>?> _post(
    List<String> candidateUrls,
    Map<String, dynamic> body, {
    String subPath = '',
    String? authToken,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final bodyJson = jsonEncode(body);
    final headers = _buildHeaders(authToken: authToken, isJson: true);
    for (final baseStr in candidateUrls) {
      try {
        final url = Uri.parse('$baseStr$subPath');
        final response = await http
            .post(url, headers: headers, body: bodyJson)
            .timeout(timeout);

        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] POST error on $baseStr$subPath: $e');
        }
      }
    }
    return null;
  }

  // Helper PATCH dengan fallback candidate URLs
  Future<Map<String, dynamic>?> _patch(
    List<String> candidateUrls,
    String subPath,
    Map<String, dynamic> body, {
    String? authToken,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final bodyJson = jsonEncode(body);
    final headers = _buildHeaders(authToken: authToken, isJson: true);
    for (final baseStr in candidateUrls) {
      try {
        final url = Uri.parse('$baseStr$subPath');
        final response = await http
            .patch(url, headers: headers, body: bodyJson)
            .timeout(timeout);

        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] PATCH error on $baseStr$subPath: $e');
        }
      }
    }
    return null;
  }

  // Helper DELETE dengan fallback candidate URLs
  Future<bool> _delete(
    List<String> candidateUrls,
    String subPath, {
    String? authToken,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final headers = _buildHeaders(authToken: authToken);
    for (final baseStr in candidateUrls) {
      try {
        final uri = Uri.parse('$baseStr$subPath');
        final response = await http
            .delete(uri, headers: headers)
            .timeout(timeout);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return true;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] DELETE error on $baseStr$subPath: $e');
        }
      }
    }
    return false;
  }

  // ===========================================================================
  // 1. PACKAGES (Paket Langganan)
  // ===========================================================================
  Future<List<Map<String, dynamic>>> fetchPackages() async {
    final res = await _get(ApiConfig.candidatePackagesUrls);
    if (res != null && res['data'] is List) {
      return (res['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  // ===========================================================================
  // 2. SUBSCRIPTIONS (Langganan Saya)
  // ===========================================================================
  Future<List<Map<String, dynamic>>> fetchSubscriptions(
    String? customerId,
  ) async {
    final query = customerId != null && customerId.isNotEmpty
        ? {'customer_id': customerId}
        : null;
    final res = await _get(
      ApiConfig.candidateSubscriptionsUrls,
      queryParams: query,
    );
    if (res != null && res['data'] is List) {
      return (res['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<bool> updateSubscriptionStatus(
    String subId, {
    String? status,
    String? pauseReason,
    bool? autoRenew,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['status'] = status;
    if (pauseReason != null) body['pause_reason'] = pauseReason;
    if (autoRenew != null) body['auto_renew'] = autoRenew ? 1 : 0;

    final res = await _patch(
      ApiConfig.candidateSubscriptionsUrls,
      '/$subId/status',
      body,
    );
    return res != null && res['success'] == true;
  }

  Future<Map<String, dynamic>?> fetchSubscriptionDailySelections(
    String subId, {
    String? date,
    String? authToken,
  }) async {
    if (subId.trim().isEmpty) return null;
    final decoded = await _get(
      ApiConfig.candidateSubscriptionsUrls,
      subPath: '/${Uri.encodeComponent(subId.trim())}/daily-selections',
      queryParams: (date != null && date.trim().isNotEmpty)
          ? {'date': date.trim()}
          : null,
      authToken: authToken,
      timeout: const Duration(seconds: 6),
    );
    if (decoded != null && decoded['success'] == true) {
      return decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : decoded;
    }
    return null;
  }

  Future<({bool success, String message})> selectSubscriptionMeal({
    required String subId,
    required String date,
    required String batch,
    required String mealId,
    String? authToken,
  }) async {
    if (subId.trim().isEmpty) {
      return (success: false, message: 'ID langganan tidak valid.');
    }
    final bodyJson = jsonEncode({
      'date': date,
      'delivery_batch': batch,
      'meal_id': mealId,
    });
    for (final baseStr in ApiConfig.candidateSubscriptionsUrls) {
      try {
        final uri = Uri.parse(
          '$baseStr/${Uri.encodeComponent(subId.trim())}/select-meal',
        );
        final response = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                if (authToken != null && authToken.trim().isNotEmpty)
                  'Authorization': 'Bearer ${authToken.trim()}',
              },
              body: bodyJson,
            )
            .timeout(const Duration(seconds: 6));

        Map<String, dynamic>? decoded;
        if (response.bodyBytes.isNotEmpty) {
          final raw = jsonDecode(utf8.decode(response.bodyBytes));
          if (raw is Map<String, dynamic>) decoded = raw;
        }
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            decoded?['success'] == true) {
          return (
            success: true,
            message:
                decoded?['message']?.toString() ??
                'Pilihan menu langganan berhasil disimpan!',
          );
        }
        if (decoded != null &&
            response.statusCode >= 400 &&
            response.statusCode < 500) {
          return (
            success: false,
            message:
                decoded['message']?.toString() ??
                'Batas waktu pemilihan menu untuk sesi ini sudah ditutup.',
          );
        }
      } catch (_) {}
    }
    return (
      success: false,
      message: 'Endpoint pemilihan menu belum merespons. Tersimpan lokal.',
    );
  }

  // ===========================================================================
  // 2b. CUSTOMER MULTI-ADDRESSES (/api/customers/:id/addresses) & GEOCODING
  // ===========================================================================
  Future<List<Map<String, dynamic>>> fetchCustomerAddresses(
    String customerId, {
    String? authToken,
  }) async {
    final cleanId = customerId.trim();
    if (cleanId.isEmpty) return [];
    final decoded = await _get(
      ApiConfig.candidateCustomerUrls,
      subPath: '/${Uri.encodeComponent(cleanId)}/addresses',
      authToken: authToken,
      timeout: const Duration(seconds: 6),
    );
    if (decoded != null && decoded['data'] is List) {
      return (decoded['data'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<Map<String, dynamic>?> saveCustomerAddress(
    String customerId,
    Map<String, dynamic> addressPayload, {
    String? authToken,
  }) async {
    final cleanId = customerId.trim();
    if (cleanId.isEmpty) return null;
    final decoded = await _post(
      ApiConfig.candidateCustomerUrls,
      addressPayload,
      subPath: '/${Uri.encodeComponent(cleanId)}/addresses',
      authToken: authToken,
      timeout: const Duration(seconds: 6),
    );
    if (decoded != null) {
      if (decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return decoded;
    }
    return null;
  }

  Future<bool> deleteCustomerAddress(
    String customerId,
    String addressId, {
    String? authToken,
  }) async {
    final cleanCustId = customerId.trim();
    final cleanAddrId = addressId.trim();
    if (cleanCustId.isEmpty || cleanAddrId.isEmpty) return false;
    return _delete(
      ApiConfig.candidateCustomerUrls,
      '/${Uri.encodeComponent(cleanCustId)}/addresses/${Uri.encodeComponent(cleanAddrId)}',
      authToken: authToken,
      timeout: const Duration(seconds: 6),
    );
  }

  Future<({String displayName, String road, String area})?> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$latitude&lon=$longitude&zoom=18&addressdetails=1',
      );
      final response = await http
          .get(
            url,
            headers: {'User-Agent': 'NutriMealApp/1.0 (flutter.nutrimeal)'},
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map<String, dynamic>) {
          final displayName = data['display_name']?.toString() ?? '';
          final address = data['address'] as Map<String, dynamic>? ?? {};
          final road =
              address['road']?.toString() ??
              address['suburb']?.toString() ??
              address['village']?.toString() ??
              'Titik Terpilih';
          final areaParts = [
            address['suburb'] ?? address['village'] ?? address['city_district'],
            address['city'] ?? address['town'] ?? address['county'],
          ].where((e) => e != null && e.toString().isNotEmpty).toList();
          final area = areaParts.isNotEmpty ? areaParts.join(', ') : '';
          return (displayName: displayName, road: road, area: area);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<({double latitude, double longitude})?> geocodeAddressText(
    String rawAddress,
  ) async {
    final trimmed = rawAddress.trim();
    if (trimmed.isEmpty || trimmed.contains('Belum ada alamat')) return null;
    final query = trimmed.toLowerCase().contains('malang')
        ? trimmed
        : '$trimmed, Malang, Indonesia';
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search',
      ).replace(
        queryParameters: {'q': query, 'format': 'json', 'limit': '1'},
      );
      final response = await http
          .get(uri, headers: {'User-Agent': 'NutriMealApp/1.0'})
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
          final first = decoded.first as Map;
          final lat = double.tryParse('${first['lat']}');
          final lon = double.tryParse('${first['lon']}');
          if (lat != null && lon != null) {
            return (latitude: lat, longitude: lon);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  // ===========================================================================
  // 3. ORDERS (Pesanan & Checkout)
  // ===========================================================================
  Future<CheckoutSlotsResponse> fetchCheckoutSlots({String? authToken}) async {
    final data = await _get(
      ApiConfig.candidateCheckoutSlotsUrls,
      authToken: authToken,
      timeout: const Duration(seconds: 5),
    );
    if (data != null) {
      return CheckoutSlotsResponse.parse(data);
    }
    return CheckoutSlotsResponse.fallbackFromWibNow(fromBackend: false);
  }

  Future<List<Map<String, dynamic>>> fetchOrders({
    String? search,
    String? status,
    String? customerId,
  }) async {
    final query = <String, String>{};
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (customerId != null && customerId.isNotEmpty) {
      query['customer_id'] = customerId;
    }

    final res = await _get(ApiConfig.candidateOrdersUrls, queryParams: query);
    if (res != null && res['data'] is List) {
      return (res['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  // ===========================================================================
  // 4. VOUCHERS (Promo & Diskon)
  // ===========================================================================
  Future<List<Map<String, dynamic>>> fetchVouchers() async {
    final res = await _get(ApiConfig.candidateVouchersUrls);
    if (res != null && res['data'] is List) {
      return (res['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<Map<String, dynamic>?> getVoucherByCode(String code) async {
    final data = await _get(
      ApiConfig.candidateVouchersUrls,
      subPath: '/code/${Uri.encodeComponent(code.trim())}',
      timeout: const Duration(seconds: 4),
    );
    if (data != null && data['data'] is Map<String, dynamic>) {
      return data['data'] as Map<String, dynamic>;
    }
    return null;
  }

  // ===========================================================================
  // 5. FAQS (Pusat Bantuan)
  // ===========================================================================
  static const List<Map<String, dynamic>> defaultFaqs = [
    {
      'id': 'faq-1',
      'category': 'Pengantaran',
      'question': 'Kapan pesanan katering saya akan diantarkan?',
      'answer':
          'Pesanan makan siang (batas checkout 00:00 - 13:00 WIB) diantarkan pukul 12:00 - 13:00 WIB, sedangkan makan malam (batas checkout 13:00 - 17:00 WIB) diantarkan pukul 18:00 - 19:00 WIB.',
      'is_active': 1,
    },
    {
      'id': 'faq-2',
      'category': 'Menu & Diet',
      'question': 'Apakah menu NutriMeal bisa disesuaikan dengan alergi saya?',
      'answer':
          'Tentu saja! Anda dapat mengatur preferensi alergi pada menu AI Planner, dan NutriBot akan menyaring bahan makanan tersebut.',
      'is_active': 1,
    },
    {
      'id': 'faq-3',
      'category': 'Pembayaran',
      'question': 'Metode pembayaran apa saja yang didukung?',
      'answer':
          'NutriMeal mendukung QRIS instan otomatis dari seluruh bank (BCA, Mandiri, BRI, BNI) dan dompet digital (GoPay, OVO, Dana, ShopeePay).',
      'is_active': 1,
    },
    {
      'id': 'faq-4',
      'category': 'Jadwal & Langganan',
      'question': 'Bagaimana cara kerja menu harian & ubah jadwal langganan?',
      'answer':
          'Paket langganan otomatis mengirimkan menu sesuai jadwal harian (Makan Siang 12:00-13:00 WIB & Makan Malam 18:00-19:00 WIB). Jika di sesi yang sama terdapat beberapa pilihan menu, Anda dapat memilih menu sebelum batas checkout (13:00 WIB untuk Siang / 17:00 WIB untuk Malam). Jika tidak memilih, sistem otomatis mengirimkan menu Best Seller hari itu. Anda juga bisa menjeda langganan atau mengubah alamat melalui menu Langganan Saya.',
      'is_active': 1,
    },
  ];

  Future<List<Map<String, dynamic>>> fetchFaqs() async {
    try {
      final res = await _get(ApiConfig.candidateFaqsUrls);
      if (res != null && res['data'] is List) {
        final raw = (res['data'] as List).cast<Map<String, dynamic>>();
        return raw.where((f) {
          final active = f['is_active'];
          return active == null || active == 1 || active == true;
        }).toList();
      }
    } catch (_) {}
    return defaultFaqs;
  }

  // ===========================================================================
  // 6. NOTIFICATIONS (Pusat Notifikasi)
  // ===========================================================================
  Future<List<Map<String, dynamic>>> fetchNotifications(
    String customerId,
  ) async {
    final localList = NotificationService.instance.inMemoryNotifications;
    final res = await _get(
      ApiConfig.candidateNotificationUrls,
      queryParams: {'customerId': customerId},
    );
    if (res != null && res['data'] is List) {
      final serverList = (res['data'] as List).cast<Map<String, dynamic>>();
      // Gabungkan server list dengan local in-memory yang belum ada di server
      final Set<String> existingIds = serverList
          .map((e) => e['id'].toString())
          .toSet();
      final combined = <Map<String, dynamic>>[...serverList];
      for (final loc in localList) {
        if (!existingIds.contains(loc['id'].toString())) {
          combined.insert(0, loc);
        }
      }
      return combined;
    }
    return List<Map<String, dynamic>>.from(localList);
  }

  Future<bool> markNotificationAsRead(int notifId, String customerId) async {
    final res = await _patch(
      ApiConfig.candidateNotificationUrls,
      '/$notifId/read',
      {'customerId': customerId},
    );
    return res != null && res['success'] == true;
  }

  Future<bool> markAllNotificationsAsRead(String customerId) async {
    final res = await _patch(ApiConfig.candidateNotificationUrls, '/read-all', {
      'customerId': customerId,
    });
    return res != null && res['success'] == true;
  }

  // ===========================================================================
  // 7. CHAT NUTRICARE (Sinkronisasi Admin Web & Mobile)
  // ===========================================================================
  Future<Map<String, dynamic>?> fetchChatConversation(
    String customerId, {
    String? customerName,
    String? customerPhone,
  }) async {
    final queryParams = <String, String>{};
    if (customerName != null && customerName.isNotEmpty) {
      queryParams['name'] = customerName;
    }
    if (customerPhone != null && customerPhone.isNotEmpty) {
      queryParams['phone'] = customerPhone;
    }

    final candidateEndpoints = ApiConfig.candidateChatConversationsUrls
        .map((url) => '$url/$customerId')
        .toList();

    final res = await _get(candidateEndpoints, queryParams: queryParams);
    if (res != null && res['data'] is Map<String, dynamic>) {
      return res['data'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<Map<String, dynamic>?> sendChatMessage({
    required String conversationId,
    required String customerId,
    required String text,
    String? customerName,
    String? customerPhone,
    Map<String, dynamic>? ticket,
  }) async {
    final body = <String, dynamic>{
      'conversationId': conversationId,
      'customerId': customerId,
      'sender': 'customer',
      'text': text,
      'customerName': customerName ?? 'Pelanggan NutriMeal',
      'customerPhone': customerPhone ?? '',
    };
    if (ticket != null) {
      body['ticket'] = ticket;
    }

    final res = await _post(ApiConfig.candidateChatMessagesUrls, body);
    if (res != null && res['data'] is Map<String, dynamic>) {
      return res['data'] as Map<String, dynamic>;
    }
    return null;
  }

  Future<bool?> fetchAdminPresence() async {
    final res = await _get(ApiConfig.candidateChatAdminPresenceUrls);
    if (res == null) return null;
    final dynamic raw =
        (res['data'] is Map ? res['data']['admin_online'] : null) ??
        res['admin_online'] ??
        res['online'];
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw != null) {
      final s = raw.toString().trim().toLowerCase();
      if (s == 'true' || s == '1' || s == 'online') return true;
      if (s == 'false' || s == '0' || s == 'offline') return false;
    }
    return null;
  }

  Future<bool> markChatAsRead(String conversationId) async {
    final res = await _patch(
      ApiConfig.candidateChatConversationsUrls,
      '/$conversationId/read',
      {'readerType': 'customer'},
    );
    return res != null && res['success'] == true;
  }
}
