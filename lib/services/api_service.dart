import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_config.dart';
import '../data/models/checkout_slot.dart';
import 'notification_service.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String? errorCode;
  final String message;

  const ApiException({
    this.statusCode,
    this.errorCode,
    required this.message,
  });

  bool get isCheckoutWindowClosed => errorCode == 'CHECKOUT_WINDOW_CLOSED';

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  // Helper GET dengan fallback candidate URLs
  Future<Map<String, dynamic>?> _get(
    List<String> candidateUrls, {
    Map<String, String>? queryParams,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    for (final baseStr in candidateUrls) {
      try {
        final uri = Uri.parse(baseStr).replace(
          queryParameters: queryParams?.isNotEmpty == true ? queryParams : null,
        );
        final response = await http.get(uri).timeout(timeout);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(response.body);
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] GET error on $baseStr: $e');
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
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final bodyJson = jsonEncode(body);
    for (final baseStr in candidateUrls) {
      try {
        final url = Uri.parse('$baseStr$subPath');
        final response = await http
            .post(
              url,
              headers: {'Content-Type': 'application/json'},
              body: bodyJson,
            )
            .timeout(timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(response.body);
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] POST error on $baseStr: $e');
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
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final bodyJson = jsonEncode(body);
    for (final baseStr in candidateUrls) {
      try {
        final url = Uri.parse('$baseStr$subPath');
        final response = await http
            .patch(
              url,
              headers: {'Content-Type': 'application/json'},
              body: bodyJson,
            )
            .timeout(timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(response.body);
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] PATCH error on $baseStr: $e');
        }
      }
    }
    return null;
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

  Future<Map<String, dynamic>?> createSubscription(
    Map<String, dynamic> data,
  ) async {
    return await _post(ApiConfig.candidateSubscriptionsUrls, data);
  }

  Future<Map<String, dynamic>?> fetchSubscriptionDailySelections(
    String subId, {
    String? date,
    String? authToken,
  }) async {
    if (subId.trim().isEmpty) return null;
    for (final baseStr in ApiConfig.candidateSubscriptionsUrls) {
      try {
        final uri = Uri.parse(
          '$baseStr/${Uri.encodeComponent(subId.trim())}/daily-selections',
        ).replace(
          queryParameters: (date != null && date.trim().isNotEmpty)
              ? {'date': date.trim()}
              : null,
        );
        final response = await http
            .get(
              uri,
              headers: {
                'Accept': 'application/json',
                if (authToken != null && authToken.trim().isNotEmpty)
                  'Authorization': 'Bearer ${authToken.trim()}',
              },
            )
            .timeout(const Duration(seconds: 6));
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic> && decoded['success'] == true) {
            return decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded;
          }
        }
      } catch (_) {}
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
    for (final baseStr in ApiConfig.candidateCustomerUrls) {
      try {
        final uri = Uri.parse(
          '$baseStr/${Uri.encodeComponent(cleanId)}/addresses',
        );
        final response = await http
            .get(
              uri,
              headers: {
                'Accept': 'application/json',
                if (authToken != null && authToken.trim().isNotEmpty)
                  'Authorization': 'Bearer ${authToken.trim()}',
              },
            )
            .timeout(const Duration(seconds: 6));
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic> && decoded['data'] is List) {
            return (decoded['data'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
          if (decoded is List) {
            return decoded
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
        }
      } catch (_) {}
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
    final bodyJson = jsonEncode(addressPayload);
    for (final baseStr in ApiConfig.candidateCustomerUrls) {
      try {
        final uri = Uri.parse(
          '$baseStr/${Uri.encodeComponent(cleanId)}/addresses',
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
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) {
            if (decoded['data'] is Map) {
              return Map<String, dynamic>.from(decoded['data'] as Map);
            }
            return decoded;
          }
        }
      } catch (_) {}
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
    for (final baseStr in ApiConfig.candidateCustomerUrls) {
      try {
        final uri = Uri.parse(
          '$baseStr/${Uri.encodeComponent(cleanCustId)}/addresses/${Uri.encodeComponent(cleanAddrId)}',
        );
        final response = await http
            .delete(
              uri,
              headers: {
                'Accept': 'application/json',
                if (authToken != null && authToken.trim().isNotEmpty)
                  'Authorization': 'Bearer ${authToken.trim()}',
              },
            )
            .timeout(const Duration(seconds: 6));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return true;
        }
      } catch (_) {}
    }
    return false;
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
    for (final baseStr in ApiConfig.candidateCheckoutSlotsUrls) {
      try {
        final uri = Uri.parse(baseStr);
        final headers = <String, String>{
          'Accept': 'application/json',
          if (authToken != null && authToken.trim().isNotEmpty)
            'Authorization': 'Bearer ${authToken.trim()}',
        };
        final response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 5));
        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            response.bodyBytes.isNotEmpty) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map<String, dynamic>) {
            return CheckoutSlotsResponse.parse(data);
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] fetchCheckoutSlots error on $baseStr: $e');
        }
      }
    }
    return CheckoutSlotsResponse.fallbackFromWibNow(fromBackend: false);
  }

  Future<Map<String, dynamic>?> createOrder(
    Map<String, dynamic> orderData, {
    String? authToken,
  }) async {
    final payload = Map<String, dynamic>.from(orderData);
    final batch = CheckoutSlot.normalizeBatch(
      payload['delivery_batch']?.toString(),
    );
    payload['delivery_batch'] ??= batch;
    payload['delivery_schedule'] ??=
        batch == 'Sore/Malam' ? '18:00 - 19:00 WIB' : '12:00 - 13:00 WIB';

    final bodyJson = jsonEncode(payload);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (authToken != null && authToken.trim().isNotEmpty)
        'Authorization': 'Bearer ${authToken.trim()}',
    };

    for (final baseStr in ApiConfig.candidateOrdersUrls) {
      try {
        final url = Uri.parse(baseStr);
        final response = await http
            .post(url, headers: headers, body: bodyJson)
            .timeout(const Duration(seconds: 8));

        Map<String, dynamic>? decoded;
        if (response.bodyBytes.isNotEmpty) {
          final raw = jsonDecode(utf8.decode(response.bodyBytes));
          if (raw is Map<String, dynamic>) {
            decoded = raw;
          }
        }

        if (response.statusCode >= 200 && response.statusCode < 300) {
          return decoded;
        }

        if (decoded != null) {
          final errCode = decoded['code']?.toString();
          final errMessage = decoded['message']?.toString();
          if (errCode != null ||
              (errMessage != null && errMessage.trim().isNotEmpty)) {
            throw ApiException(
              statusCode: response.statusCode,
              errorCode: errCode,
              message: (errMessage != null && errMessage.trim().isNotEmpty)
                  ? errMessage
                  : 'Gagal membuat pesanan (${response.statusCode}).',
            );
          }
        }
      } on ApiException {
        rethrow;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[ApiService] createOrder error on $baseStr: $e');
        }
      }
    }
    return null;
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
    for (final baseStr in ApiConfig.candidateVouchersUrls) {
      try {
        final url = Uri.parse(
          '$baseStr/code/${Uri.encodeComponent(code.trim())}',
        );
        final response = await http
            .get(url)
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is Map<String, dynamic> && data['data'] != null) {
            return data['data'] as Map<String, dynamic>;
          }
        }
      } catch (_) {}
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
          'Pesanan makan siang (batas checkout 00:00 - 11:00 WIB) diantarkan pukul 12:00 - 13:00 WIB, sedangkan makan malam (batas checkout 13:00 - 17:00 WIB) diantarkan pukul 18:00 - 19:00 WIB.',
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
          'Paket langganan otomatis mengirimkan menu sesuai jadwal harian (Makan Siang 12:00-13:00 WIB & Makan Malam 18:00-19:00 WIB). Jika di sesi yang sama terdapat beberapa pilihan menu, Anda dapat memilih menu sebelum batas checkout (11:00 WIB untuk Siang / 17:00 WIB untuk Malam). Jika tidak memilih, sistem otomatis mengirimkan menu Best Seller hari itu. Anda juga bisa menjeda langganan atau mengubah alamat melalui menu Langganan Saya.',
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
