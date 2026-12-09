import 'package:image_picker/image_picker.dart' show XFile;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../core/constants/api_config.dart';
import '../data/local/preferences/preferences_service.dart';
import '../data/local/secure/secure_storage_service.dart';
import '../services/notification_service.dart';

class AuthController extends ChangeNotifier {
  // Google Sign-In instance untuk autentikasi akun Google resmi
  late final GoogleSignIn _googleSignIn;

  AuthController() {
    _googleSignIn = GoogleSignIn(
      serverClientId: ApiConfig.webClientId,
      scopes: const ['email', 'profile'],
    );

    // Requirement 3: Pulihkan sesi pengguna dari secure storage saat app dibuka
    restoreSession();
  }

  // Loading & Session State
  bool _isLoading = false;
  bool _isLoggedIn = false;
  String? _currentUserEmail;
  String? _currentUserName;
  String? _authToken;
  String? _customerId;
  String? _backendMessage;

  // Form Validation Errors
  String? _namaError;
  String? _emailError;
  String? _whatsappError;
  String? _passwordError;
  String? _konfirmasiPasswordError;
  String? _forgotPasswordEmailError;

  // General error message (for backend errors)
  String? _generalError;

  // Extended Customer Profile Data (synchronized with MySQL Backend)
  // Akun baru harus benar-benar kosongan
  String? _customerPhone;
  String? _customerAvatarUrl;
  String? _customerAddress;
  double _customerHeight = 0.0;
  double _customerWeight = 0.0;
  int _customerAge = 0;
  List<String> _customerAllergies = [];
  String _customerDietGoal = 'Belum diatur';
  int _customerTargetCalories = 0;
  bool _customerTwoFactorAuth = false;
  bool _isEmailVerified = false;

  void _resetCustomerProfile() {
    _customerAvatarUrl = null;
    _customerPhone = null;
    _customerAddress = null;
    _customerHeight = 0.0;
    _customerWeight = 0.0;
    _customerAge = 0;
    _customerAllergies = [];
    _customerDietGoal = 'Belum diatur';
    _customerTargetCalories = 0;
    _customerTwoFactorAuth = false;
    _isEmailVerified = false;
  }

  // Selected Google Account (only set after successful real Google Sign-In)
  RealGoogleUser? _selectedGoogleAccount;

  // Getters
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _isLoggedIn;
  String? get currentUserEmail => _currentUserEmail;
  String? get currentUserName => _currentUserName;
  String? get customerName => _currentUserName;
  String? get authToken => _authToken;
  String? get customerId => _customerId;
  String? get backendMessage => _backendMessage;
  String? get generalError => _generalError;

  // Profile Getters
  String? get customerPhone => _customerPhone;
  String? get customerAvatarUrl => _customerAvatarUrl;
  String? get customerAddress => _customerAddress;
  double get customerHeight => _customerHeight;
  double get customerWeight => _customerWeight;
  int get customerAge => _customerAge;
  List<String> get customerAllergies => _customerAllergies;
  String get customerDietGoal => _customerDietGoal;
  int get customerTargetCalories => _customerTargetCalories;
  bool get customerTwoFactorAuth => _customerTwoFactorAuth;
  bool get isEmailVerified => _isEmailVerified;

  String? get namaError => _namaError;
  String? get emailError => _emailError;
  String? get whatsappError => _whatsappError;
  String? get passwordError => _passwordError;
  String? get konfirmasiPasswordError => _konfirmasiPasswordError;
  String? get forgotPasswordEmailError => _forgotPasswordEmailError;

  // For Google Sign-In (real), expose basic info
  RealGoogleUser? get selectedGoogleAccount => _selectedGoogleAccount;

  // Requirement 3: Restore session from FlutterSecureStorage
  Future<void> restoreSession() async {
    try {
      final creds = await SecureStorageService.instance.getUserCredentials();
      final token = creds['token'];
      if (token != null && token.isNotEmpty) {
        _authToken = token;
        _customerId = creds['userId'];
        _currentUserName = creds['name'];
        _currentUserEmail = creds['email'];
        _isLoggedIn = true;
        notifyListeners();
        if (kDebugMode) {
          print(
            '[NutriMeal Auth] 🔐 Sesi berhasil dipulihkan dari FlutterSecureStorage: $_currentUserEmail',
          );
        }
      }
    } catch (e) {
      if (kDebugMode)
        print(
          '[NutriMeal Auth] ⚠️ Gagal memulihkan sesi dari secure storage: $e',
        );
    }
  }

  /// Normalisasi nomor telepon Indonesia agar 0857..., +62857..., 62857... konsisten
  static String normalizePhoneNumber(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('62')) {
      digits = '0${digits.substring(2)}';
    } else if (digits.startsWith('8') && digits.length >= 9) {
      digits = '0$digits';
    }
    return digits;
  }

  // Validation Logic
  void clearErrors() {
    _namaError = null;
    _emailError = null;
    _whatsappError = null;
    _passwordError = null;
    _konfirmasiPasswordError = null;
    _forgotPasswordEmailError = null;
    _generalError = null;
    notifyListeners();
  }

  void setValidationErrorsManual({String? emailErr, String? passwordErr}) {
    _emailError = emailErr;
    _passwordError = passwordErr;
    notifyListeners();
  }

  bool validateLoginForm(String email, String password) {
    clearErrors();
    bool isValid = true;

    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      _emailError = 'Email tidak boleh kosong';
      isValid = false;
    } else if (!trimmedEmail.contains('@')) {
      _emailError = 'Format email tidak valid';
      isValid = false;
    }

    if (password.isEmpty) {
      _passwordError = 'Password tidak boleh kosong';
      isValid = false;
    }

    notifyListeners();
    return isValid;
  }

  bool validateRegisterForm({
    required String nama,
    required String email,
    required String whatsapp,
    required String password,
    required String konfirmasiPassword,
  }) {
    clearErrors();
    bool isValid = true;

    if (nama.trim().isEmpty) {
      _namaError = 'Nama lengkap tidak boleh kosong';
      isValid = false;
    }

    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      _emailError = 'Email tidak boleh kosong';
      isValid = false;
    } else if (!trimmedEmail.contains('@')) {
      _emailError = 'Format email tidak valid';
      isValid = false;
    }

    if (whatsapp.trim().isEmpty) {
      _whatsappError = 'Nomor WhatsApp tidak boleh kosong';
      isValid = false;
    }

    if (password.isEmpty) {
      _passwordError = 'Password minimal 8 karakter mengandung angka';
      isValid = false;
    } else if (password.length < 8 || !RegExp(r'\d').hasMatch(password)) {
      _passwordError = 'Password minimal 8 karakter mengandung angka';
      isValid = false;
    }

    if (konfirmasiPassword.isEmpty) {
      _konfirmasiPasswordError = 'Konfirmasi password tidak boleh kosong';
      isValid = false;
    } else if (password != konfirmasiPassword) {
      _konfirmasiPasswordError = 'Konfirmasi password tidak cocok';
      isValid = false;
    }

    notifyListeners();
    return isValid;
  }

  bool validateForgotPassword(String email) {
    _forgotPasswordEmailError = null;
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      _forgotPasswordEmailError = 'Masukkan alamat email Anda';
      notifyListeners();
      return false;
    }
    if (!trimmed.contains('@')) {
      _forgotPasswordEmailError = 'Format email tidak valid';
      notifyListeners();
      return false;
    }
    notifyListeners();
    return true;
  }

  // =========================================================
  // LOGIN — Wajib ke Backend. Tidak ada fallback/dummy.
  // =========================================================
  Future<bool> login(String email, String password) async {
    if (!validateLoginForm(email, password)) return false;

    _isLoading = true;
    _generalError = null;
    notifyListeners();

    try {
      final candidateUrls = ApiConfig.candidateLoginUrls;
      Map<String, dynamic>? successData;

      for (final urlStr in candidateUrls) {
        try {
          final url = Uri.parse(urlStr);
          if (kDebugMode) print('[NutriMeal Auth] Login ke: $url');

          final response = await http
              .post(
                url,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({'email': email.trim(), 'password': password}),
              )
              .timeout(const Duration(seconds: 6));

          final data = jsonDecode(response.body) as Map<String, dynamic>;

          if (response.statusCode == 200 && data['success'] == true) {
            successData = data;
            break;
          } else {
            // Backend berhasil dihubungi namun menolak kredensial atau error
            _generalError = data['message'] ?? 'Email atau password salah.';
            _isLoading = false;
            notifyListeners();
            return false;
          }
        } on Exception catch (e) {
          if (kDebugMode) print('[NutriMeal Auth] ⚠️ Gagal di $urlStr: $e');
          continue;
        }
      }

      if (successData == null) {
        _generalError =
            'Tidak dapat terhubung ke server. Cek koneksi jaringan.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Berhasil login dari backend
      _resetCustomerProfile(); // Bersihkan profil lama agar akun baru tidak mewarisi foto lama
      final customerData = successData['data'];
      _authToken = customerData?['token'];
      _customerId = customerData?['customer']?['id'] ?? customerData?['id'];
      _currentUserName =
          customerData?['customer']?['name'] ??
          customerData?['name'] ??
          email.split('@').first;
      _currentUserEmail =
          customerData?['customer']?['email'] ??
          customerData?['email'] ??
          email;
      _isLoggedIn = true;
      _backendMessage = 'Login berhasil';

      if (customerData?['customer'] != null) {
        _applyCustomerData(customerData['customer']);
      } else {
        await fetchCustomerProfile();
      }

      // Requirement 3.a: Simpan token & kredensial ke flutter_secure_storage
      if (_authToken != null) {
        await SecureStorageService.instance.saveUserCredentials(
          token: _authToken,
          userId: _customerId,
          email: _currentUserEmail,
          name: _currentUserName,
        );
      }

      // Sinkronkan token FCM ke backend untuk push notification
      NotificationService.instance.sendTokenToBackend(
        NotificationService.instance.fcmToken,
        customerId: _customerId,
      );

      if (kDebugMode)
        print(
          '[NutriMeal Auth] ✅ Login berhasil & tersimpan di SecureStorage: $_currentUserEmail',
        );
    } catch (e) {
      _generalError = 'Terjadi kesalahan: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    _isLoading = false;
    notifyListeners();
    return true;
  }

  // =========================================================
  // REGISTER — Wajib ke Backend. Tidak ada fallback/dummy.
  // =========================================================
  Future<bool> register({
    required String nama,
    required String email,
    required String whatsapp,
    required String password,
    required String konfirmasiPassword,
  }) async {
    if (!validateRegisterForm(
      nama: nama,
      email: email,
      whatsapp: whatsapp,
      password: password,
      konfirmasiPassword: konfirmasiPassword,
    )) {
      return false;
    }

    _isLoading = true;
    _generalError = null;
    notifyListeners();

    try {
      // Daftar customer via endpoint customer-register (simpan password ke DB)
      final normalizedPhone = normalizePhoneNumber(whatsapp);
      final resData = await _postToBackend(ApiConfig.candidateRegisterUrls, {
        'name': nama.trim(),
        'email': email.trim().toLowerCase(),
        'phone': normalizedPhone.isNotEmpty ? normalizedPhone : whatsapp.trim(),
        'password': password,
      });

      if (resData == null) {
        _generalError =
            'Tidak dapat terhubung ke server. Cek koneksi jaringan.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (resData['success'] != true) {
        final msg = (resData['message'] ?? 'Pendaftaran gagal.').toString();
        final lower = msg.toLowerCase();
        if (lower.contains('nomor') ||
            lower.contains('phone') ||
            lower.contains('whatsapp') ||
            lower.contains('telepon')) {
          _whatsappError = msg;
        } else if (lower.contains('email')) {
          _emailError = msg;
        }
        _generalError = msg;
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Sukses menyimpan ke database
      // Jangan langsung login otomatis, agar user login manual terlebih dahulu
      _resetCustomerProfile(); // Bersihkan seluruh profil akun lama
      _authToken = null;
      _customerId = null;
      _currentUserName = null;
      _currentUserEmail = null;
      _isLoggedIn = false;
      _backendMessage = 'Pendaftaran berhasil. Silakan masuk dengan akun Anda.';

      if (kDebugMode)
        print(
          '[NutriMeal Auth] 🚀 Register berhasil tersimpan di DB: ${email.trim()}',
        );
    } catch (e) {
      _generalError = 'Terjadi kesalahan: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    _isLoading = false;
    notifyListeners();
    return true;
  }

  // =========================================================
  // GOOGLE SIGN-IN RESMI (Native Google Sign-In SDK)
  // =========================================================
  Future<bool> signInWithRealGoogle() async {
    _isLoading = true;
    _generalError = null;
    _backendMessage = null;
    notifyListeners();

    try {
      if (kDebugMode) {
        print('[NutriMeal Auth] Membuka jendela resmi Google Sign-In...');
      }

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        if (kDebugMode) {
          print('[NutriMeal Auth] Pengguna membatalkan pemilihan akun Google.');
        }
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null || idToken.trim().isEmpty) {
        _generalError =
            'Gagal mendapatkan idToken dari Google. Pastikan Web Client ID & SHA-1 Android sudah cocok di Google Cloud Console.';
        await _googleSignIn.signOut().catchError((_) => null);
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (kDebugMode) {
        print('[NutriMeal Auth] Akun Google terpilih: ${googleUser.email}');
      }

      final resData = await _postToBackend(ApiConfig.candidateGoogleAuthUrls, {
        'idToken': idToken,
        'email': googleUser.email,
        'name': googleUser.displayName ?? googleUser.email.split('@').first,
        'googleId': googleUser.id,
        'photoUrl': googleUser.photoUrl,
      });

      if (resData == null) {
        _generalError =
            'Tidak dapat terhubung ke server setelah Google Sign-In.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (resData['success'] != true) {
        _generalError =
            resData['message'] ?? 'Login Google gagal diverifikasi backend.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final customerData = resData['data'];
      final customerObj = customerData is Map ? customerData['customer'] : null;
      _authToken = customerData is Map ? customerData['token']?.toString() : null;
      _applyCustomerData(customerObj);

      _customerId ??= (customerObj is Map ? customerObj['id']?.toString() : null);
      _currentUserName ??= googleUser.displayName ?? googleUser.email.split('@').first;
      _currentUserEmail ??= googleUser.email;
      if ((_customerAvatarUrl == null || _customerAvatarUrl!.trim().isEmpty) &&
          googleUser.photoUrl != null &&
          googleUser.photoUrl!.trim().isNotEmpty) {
        _customerAvatarUrl = googleUser.photoUrl;
      }
      _isLoggedIn = true;
      _selectedGoogleAccount = RealGoogleUser(
        name: _currentUserName ?? googleUser.displayName ?? 'Pengguna Google',
        email: _currentUserEmail ?? googleUser.email,
        photoUrl: _customerAvatarUrl ?? googleUser.photoUrl,
      );
      _backendMessage = 'Tersambung via Akun Google Resmi';

      if (kDebugMode) {
        print('[NutriMeal Auth] ✅ Google Sign-In berhasil: $_currentUserEmail');
      }

      // Requirement 3.a: Simpan token Google / backend ke flutter_secure_storage
      if (_authToken != null) {
        await SecureStorageService.instance.saveUserCredentials(
          token: _authToken,
          userId: _customerId,
          email: _currentUserEmail,
          name: _currentUserName,
        );
      }

      // Sinkronkan token FCM ke backend untuk push notification
      NotificationService.instance.sendTokenToBackend(
        NotificationService.instance.fcmToken,
        customerId: _customerId,
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } on PlatformException catch (e) {
      final raw = '${e.code} ${e.message ?? ''} ${e.details ?? ''}';
      if (kDebugMode) {
        print('[NutriMeal Auth] PlatformException Google Sign-In: $raw');
      }
      await _googleSignIn.signOut().catchError((_) => null);
      if (raw.contains('sign_in_canceled') || raw.contains('12501')) {
        _generalError = null;
      } else if (raw.contains('ApiException: 10') ||
          raw.contains('DEVELOPER_ERROR')) {
        _generalError =
            'Konfigurasi Google Sign-In belum cocok (ApiException 10: SHA-1 / OAuth Client ID Android untuk package com.nutrimeal.app belum terdaftar di proyek GCP yang sama dengan Web Client ID).';
      } else if (raw.contains('ApiException: 7') ||
          raw.contains('network_error')) {
        _generalError =
            'Koneksi internet bermasalah saat menghubungi Google Sign-In.';
      } else if (raw.contains('12500')) {
        _generalError =
            'Google Sign-In gagal (12500). Periksa OAuth Consent Screen / perbarui Google Play Services di perangkat.';
      } else {
        _generalError =
            'Google Sign-In gagal (${e.code}): ${e.message ?? 'Terjadi kesalahan'}';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      if (kDebugMode) print('[NutriMeal Auth] Error Google Sign-In: $e');
      await _googleSignIn.signOut().catchError((_) => null);
      _generalError = 'Google Sign-In error: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // =========================================================
  // Helper: POST ke backend — coba beberapa URL
  // =========================================================
  Future<Map<String, dynamic>?> _postToBackend(
    List<String> candidateUrls,
    Map<String, dynamic> body,
  ) async {
    final jsonBody = jsonEncode(body);

    for (final urlStr in candidateUrls) {
      try {
        final url = Uri.parse(urlStr);
        if (kDebugMode) print('[NutriMeal Auth] POST ke: $url');

        final response = await http
            .post(
              url,
              headers: {'Content-Type': 'application/json'},
              body: jsonBody,
            )
            .timeout(const Duration(seconds: 6));

        final data = jsonDecode(response.body) as Map<String, dynamic>;

        if (kDebugMode) {
          if (data['success'] == true) {
            print('[NutriMeal Auth] ✅ Berhasil terhubung ke: $url');
          } else {
            print(
              '[NutriMeal Auth] ⚠️ Backend response (${response.statusCode}) di $url: ${data['message']}',
            );
          }
        }
        return data;
      } on Exception catch (e) {
        if (kDebugMode)
          print('[NutriMeal Auth] ⚠️ Tidak dapat dijangkau $urlStr: $e');
        continue;
      }
    }
    return null;
  }

  // =========================================================
  // SYNC CUSTOMER PROFILE DENGAN BACKEND (MySQL)
  // =========================================================
  void _applyCustomerData(dynamic data) {
    if (data == null) return;
    if (data['id'] != null) _customerId = data['id'].toString();
    if (data['name'] != null && data['name'].toString().isNotEmpty) {
      _currentUserName = data['name'].toString();
    }
    if (data['email'] != null && data['email'].toString().isNotEmpty) {
      _currentUserEmail = data['email'].toString();
    }
    _customerPhone =
        (data['phone'] != null && data['phone'].toString().trim().isNotEmpty)
        ? data['phone'].toString().trim()
        : null;

    // SANGAT PENTING: Jika di database avatar_url kosong/null, pastikan direset menjadi null
    // agar akun baru TIDAK mewarisi foto profil akun sebelumnya!
    final rawAvatar = data['avatar_url'];
    if (rawAvatar != null &&
        rawAvatar.toString().trim().isNotEmpty &&
        rawAvatar.toString().trim() != 'null') {
      _customerAvatarUrl = rawAvatar.toString().trim();
    } else {
      _customerAvatarUrl = null;
    }

    _customerAddress =
        (data['address'] != null &&
            data['address'].toString().trim().isNotEmpty)
        ? data['address'].toString().trim()
        : null;

    if (data['height_cm'] != null) {
      _customerHeight = double.tryParse(data['height_cm'].toString()) ?? 0.0;
    }
    if (data['weight_kg'] != null) {
      _customerWeight = double.tryParse(data['weight_kg'].toString()) ?? 0.0;
    }
    if (data['age'] != null) {
      _customerAge = int.tryParse(data['age'].toString()) ?? 0;
    }
    if (data['target_calories'] != null) {
      _customerTargetCalories =
          int.tryParse(data['target_calories'].toString()) ?? 0;
    }
    if (data['dietary_goals'] != null) {
      if (data['dietary_goals'] is List) {
        final list = data['dietary_goals'] as List;
        _customerDietGoal = list.isNotEmpty
            ? list.first.toString()
            : 'Belum diatur';
      } else {
        _customerDietGoal = data['dietary_goals'].toString();
      }
    }
    if (data['allergies'] != null) {
      if (data['allergies'] is List) {
        _customerAllergies = (data['allergies'] as List)
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList();
      } else if (data['allergies'] is String) {
        _customerAllergies = data['allergies']
            .toString()
            .split(',')
            .map((e) => e.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
    } else {
      _customerAllergies = [];
    }
    if (data['two_factor_auth'] != null) {
      _customerTwoFactorAuth =
          data['two_factor_auth'] == 1 ||
          data['two_factor_auth'] == true ||
          data['two_factor_auth'] == '1';
    }
    final rawVerified =
        data['email_verified'] ?? data['is_verified'] ?? data['verified'];
    if (rawVerified != null) {
      _isEmailVerified =
          rawVerified == true ||
          rawVerified == 1 ||
          rawVerified.toString() == '1' ||
          rawVerified.toString().toLowerCase() == 'true';
    } else if (data['email_verified_at'] != null &&
        data['email_verified_at'].toString().trim().isNotEmpty &&
        data['email_verified_at'].toString().trim() != 'null') {
      _isEmailVerified = true;
    }
  }

  Future<void> fetchCustomerProfile() async {
    final token = _authToken;
    final id = _customerId;
    final email = _currentUserEmail;

    for (final urlStr in ApiConfig.candidateCustomerMeUrls) {
      try {
        final uri = Uri.parse(urlStr).replace(
          queryParameters: {
            if (id != null && id.isNotEmpty) 'id': id,
            if (email != null && email.isNotEmpty) 'email': email,
          },
        );

        final response = await http
            .get(
              uri,
              headers: {
                'Content-Type': 'application/json',
                if (token != null && token.isNotEmpty)
                  'Authorization': 'Bearer $token',
              },
            )
            .timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
          final json = jsonDecode(response.body);
          if (json['success'] == true && json['data'] != null) {
            _applyCustomerData(json['data']);
            notifyListeners();
            return;
          }
        } else if (response.statusCode == 401) {
          if (kDebugMode) {
            print(
              '[NutriMeal Auth] Token sesi ditolak (401), membersihkan sesi.',
            );
          }
          await logout();
          return;
        }
      } catch (e) {
        if (kDebugMode) print('[NutriMeal Auth] fetchCustomerProfile err: $e');
      }
    }

    if (id != null && id.isNotEmpty) {
      for (final base in ApiConfig.candidateCustomerUrls) {
        try {
          final url = Uri.parse('$base/$id');
          final response = await http
              .get(
                url,
                headers: {
                  'Content-Type': 'application/json',
                  if (token != null && token.isNotEmpty)
                    'Authorization': 'Bearer $token',
                },
              )
              .timeout(const Duration(seconds: 5));

          if (response.statusCode == 200) {
            final json = jsonDecode(response.body);
            if (json['success'] == true && json['data'] != null) {
              _applyCustomerData(json['data']);
              notifyListeners();
              return;
            }
          }
        } catch (_) {}
      }
    }
  }

  Future<bool> updateCustomerProfile({
    String? name,
    String? email,
    String? phone,
    String? avatarUrl,
    String? address,
    double? heightCm,
    double? weightKg,
    int? age,
    List<String>? allergies,
    String? dietaryGoals,
    int? targetCalories,
    bool? twoFactorAuth,
  }) async {
    _isLoading = true;
    _generalError = null;
    notifyListeners();

    // Pastikan _customerId valid. Jika belum ada, coba pulihkan dari sesi backend/email
    if (_customerId == null || _customerId!.isEmpty) {
      await fetchCustomerProfile();
    }

    if ((_customerId == null || _customerId!.isEmpty) &&
        _currentUserEmail != null &&
        _currentUserEmail!.isNotEmpty) {
      for (final base in ApiConfig.candidateCustomerUrls) {
        try {
          final uri = Uri.parse('$base?search=$_currentUserEmail');
          final res = await http.get(uri).timeout(const Duration(seconds: 4));
          if (res.statusCode == 200) {
            final data = jsonDecode(res.body);
            final list = data['data'] as List?;
            if (list != null && list.isNotEmpty) {
              final matched = list.firstWhere(
                (c) =>
                    c['email']?.toString().toLowerCase() ==
                    _currentUserEmail!.toLowerCase(),
                orElse: () => list.first,
              );
              if (matched != null && matched['id'] != null) {
                _customerId = matched['id'].toString();
                if (kDebugMode)
                  print(
                    '[NutriMeal Auth] ✅ Berhasil menemukan customerId dari email: $_customerId',
                  );
                break;
              }
            }
          }
        } catch (_) {}
      }
    }

    final targetId = _customerId;
    if (targetId == null || targetId.isEmpty) {
      _generalError =
          'ID akun tidak ditemukan. Silakan login ulang sebelum menyimpan.';
      _isLoading = false;
      notifyListeners();
      return false;
    }

    final normalizedPhone = phone != null
        ? normalizePhoneNumber(phone)
        : (_customerPhone != null ? normalizePhoneNumber(_customerPhone!) : '');

    final payload = <String, dynamic>{
      'name': name ?? _currentUserName ?? '',
      'email': (email ?? _currentUserEmail ?? '').trim().toLowerCase(),
      'phone': normalizedPhone,
      'avatar_url': avatarUrl ?? _customerAvatarUrl,
      'address': address ?? _customerAddress ?? '',
      'height_cm': heightCm ?? _customerHeight,
      'weight_kg': weightKg ?? _customerWeight,
      'age': age ?? _customerAge,
      'allergies': allergies ?? _customerAllergies,
      'dietary_goals': dietaryGoals ?? _customerDietGoal,
      'target_calories': targetCalories ?? _customerTargetCalories,
      'two_factor_auth': (twoFactorAuth ?? _customerTwoFactorAuth) ? 1 : 0,
    };

    for (final base in ApiConfig.candidateCustomerUrls) {
      try {
        final url = Uri.parse('$base/$targetId');
        if (kDebugMode) print('[NutriMeal Auth] PUT customer profile ke: $url');

        final response = await http
            .put(
              url,
              headers: {
                'Content-Type': 'application/json',
                if (_authToken != null && _authToken!.isNotEmpty)
                  'Authorization': 'Bearer $_authToken',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 6));

        Map<String, dynamic> data = {};
        if (response.body.isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        }
        if (response.statusCode == 200 && data['success'] == true) {
          final prevEmail = _currentUserEmail?.trim().toLowerCase();
          _applyCustomerData(data['data'] ?? payload);
          if (email != null &&
              prevEmail != null &&
              email.trim().toLowerCase() != prevEmail &&
              (data['data'] is! Map ||
                  (data['data']['is_verified'] == null &&
                      data['data']['email_verified'] == null))) {
            _isEmailVerified = false;
          }
          await SecureStorageService.instance.saveUserCredentials(
            token: _authToken,
            userId: _customerId,
            email: _currentUserEmail,
            name: _currentUserName,
          );
          _isLoading = false;
          notifyListeners();
          return true;
        } else {
          _generalError =
              data['message']?.toString() ??
              'Gagal memperbarui profil di server (${response.statusCode}).';
          if (response.statusCode >= 400 && response.statusCode < 500) {
            break;
          }
        }
      } catch (e) {
        if (kDebugMode)
          print('[NutriMeal Auth] Gagal PUT customer ke $base: $e');
        continue;
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<({bool success, String message})> sendEmailVerification({
    String? email,
  }) async {
    final targetEmail = (email ?? _currentUserEmail ?? '').trim();
    if (targetEmail.isEmpty || !targetEmail.contains('@')) {
      return (success: false, message: 'Alamat email tidak valid.');
    }

    for (final urlStr in ApiConfig.candidateSendVerificationUrls) {
      try {
        final response = await http
            .post(
              Uri.parse(urlStr),
              headers: {
                'Content-Type': 'application/json',
                if (_authToken != null && _authToken!.isNotEmpty)
                  'Authorization': 'Bearer $_authToken',
              },
              body: jsonEncode({
                'email': targetEmail,
                if (_customerId != null && _customerId!.isNotEmpty)
                  'customer_id': _customerId,
              }),
            )
            .timeout(const Duration(seconds: 8));

        Map<String, dynamic> data = {};
        if (response.body.isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) data = decoded;
        }

        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            data['success'] == true) {
          return (
            success: true,
            message:
                data['message']?.toString() ??
                'Kode verifikasi dikirim ke $targetEmail.',
          );
        } else {
          final msg =
              data['message']?.toString() ??
              'Gagal mengirim kode verifikasi (${response.statusCode}).';
          if (response.statusCode >= 400 && response.statusCode < 500) {
            return (success: false, message: msg);
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[NutriMeal Auth] sendEmailVerification err: $e');
        }
      }
    }

    return (
      success: false,
      message: 'Tidak dapat terhubung ke server untuk mengirim kode OTP.',
    );
  }

  Future<({bool success, String message})> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final targetEmail = email.trim();
    final cleanOtp = otp.trim();
    if (targetEmail.isEmpty || cleanOtp.length < 4) {
      return (
        success: false,
        message: 'Harap masukkan kode verifikasi yang valid.',
      );
    }

    for (final urlStr in ApiConfig.candidateVerifyEmailUrls) {
      try {
        final response = await http
            .post(
              Uri.parse(urlStr),
              headers: {
                'Content-Type': 'application/json',
                if (_authToken != null && _authToken!.isNotEmpty)
                  'Authorization': 'Bearer $_authToken',
              },
              body: jsonEncode({
                'email': targetEmail,
                'otp': cleanOtp,
                if (_customerId != null && _customerId!.isNotEmpty)
                  'customer_id': _customerId,
              }),
            )
            .timeout(const Duration(seconds: 8));

        Map<String, dynamic> data = {};
        if (response.body.isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) data = decoded;
        }

        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            data['success'] == true) {
          if (data['data'] is Map) {
            _applyCustomerData(data['data']);
          }
          _isEmailVerified = true;
          notifyListeners();
          return (
            success: true,
            message:
                data['message']?.toString() ?? 'Email berhasil diverifikasi!',
          );
        } else {
          final msg =
              data['message']?.toString() ??
              'Kode verifikasi salah atau sudah kedaluwarsa.';
          if (response.statusCode >= 400 && response.statusCode < 500) {
            return (success: false, message: msg);
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[NutriMeal Auth] verifyEmailOtp err: $e');
        }
      }
    }

    return (
      success: false,
      message: 'Tidak dapat terhubung ke server untuk memverifikasi OTP.',
    );
  }

  // =========================================================
  // FORGOT PASSWORD VIA REAL EMAIL OTP
  // =========================================================
  Future<({bool success, String message})> sendForgotPasswordOtp({
    required String email,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      return (success: false, message: 'Email tidak boleh kosong.');
    }

    _isLoading = true;
    _generalError = null;
    notifyListeners();

    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      final body = jsonEncode({'email': trimmedEmail});

      for (final urlStr in ApiConfig.candidateForgotPasswordSendOtpUrls) {
        try {
          final response = await http
              .post(Uri.parse(urlStr), headers: headers, body: body)
              .timeout(const Duration(seconds: 10));

          Map<String, dynamic>? data;
          if (response.bodyBytes.isNotEmpty) {
            final decoded = jsonDecode(utf8.decode(response.bodyBytes));
            if (decoded is Map<String, dynamic>) {
              data = decoded;
            }
          }

          if (response.statusCode >= 200 &&
              response.statusCode < 300 &&
              data?['success'] == true) {
            return (
              success: true,
              message:
                  data?['message']?.toString() ??
                  'Kode OTP reset kata sandi telah dikirim ke email Anda.',
            );
          }

          if (data != null &&
              response.statusCode >= 400 &&
              response.statusCode < 500) {
            final msg =
                data['message']?.toString() ??
                'Email tidak terdaftar atau gagal mengirim OTP.';
            _generalError = msg;
            return (success: false, message: msg);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[NutriMeal Auth] sendForgotPasswordOtp err on $urlStr: $e');
          }
        }
      }

      const fallbackMsg =
          'Tidak dapat terhubung ke server untuk mengirim kode OTP reset kata sandi.';
      _generalError = fallbackMsg;
      return (success: false, message: fallbackMsg);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<({bool success, String message, String? resetToken})>
  verifyForgotPasswordOtp({required String email, required String otp}) async {
    final trimmedEmail = email.trim();
    final trimmedOtp = otp.trim();
    if (trimmedEmail.isEmpty || trimmedOtp.length < 4) {
      return (
        success: false,
        message: 'Masukkan email dan 4 digit kode OTP dengan lengkap.',
        resetToken: null,
      );
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final body = jsonEncode({'email': trimmedEmail, 'otp': trimmedOtp});

    for (final urlStr in ApiConfig.candidateForgotPasswordVerifyOtpUrls) {
      try {
        final response = await http
            .post(Uri.parse(urlStr), headers: headers, body: body)
            .timeout(const Duration(seconds: 10));

        Map<String, dynamic>? data;
        if (response.bodyBytes.isNotEmpty) {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        }

        if (response.statusCode >= 200 &&
            response.statusCode < 300 &&
            data?['success'] == true) {
          final d = data?['data'];
          final token =
              data?['reset_token']?.toString() ??
              (d is Map ? d['reset_token']?.toString() : null);
          return (
            success: true,
            message: data?['message']?.toString() ?? 'Kode OTP valid!',
            resetToken: token,
          );
        }

        if (data != null &&
            response.statusCode >= 400 &&
            response.statusCode < 500) {
          return (
            success: false,
            message:
                data['message']?.toString() ??
                'Kode OTP salah atau sudah kedaluwarsa.',
            resetToken: null,
          );
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[NutriMeal Auth] verifyForgotPasswordOtp err on $urlStr: $e');
        }
      }
    }

    return (
      success: false,
      message: 'Tidak dapat terhubung ke server untuk memverifikasi kode OTP.',
      resetToken: null,
    );
  }

  Future<({bool success, String message})> resetPasswordWithOtp({
    required String email,
    required String otp,
    required String newPassword,
    String? resetToken,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedOtp = otp.trim();
    if (trimmedEmail.isEmpty || newPassword.length < 8) {
      return (
        success: false,
        message: 'Kata sandi baru minimal harus 8 karakter.',
      );
    }

    _isLoading = true;
    _generalError = null;
    notifyListeners();

    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      final payload = <String, dynamic>{
        'email': trimmedEmail,
        'otp': trimmedOtp,
        'new_password': newPassword,
        if (resetToken != null && resetToken.trim().isNotEmpty)
          'reset_token': resetToken.trim(),
      };
      final body = jsonEncode(payload);

      for (final urlStr in ApiConfig.candidateResetPasswordUrls) {
        try {
          final response = await http
              .post(Uri.parse(urlStr), headers: headers, body: body)
              .timeout(const Duration(seconds: 10));

          Map<String, dynamic>? data;
          if (response.bodyBytes.isNotEmpty) {
            final decoded = jsonDecode(utf8.decode(response.bodyBytes));
            if (decoded is Map<String, dynamic>) {
              data = decoded;
            }
          }

          if (response.statusCode >= 200 &&
              response.statusCode < 300 &&
              data?['success'] == true) {
            return (
              success: true,
              message:
                  data?['message']?.toString() ??
                  'Kata sandi berhasil diperbarui! Silakan login kembali.',
            );
          }

          if (data != null &&
              response.statusCode >= 400 &&
              response.statusCode < 500) {
            return (
              success: false,
              message:
                  data['message']?.toString() ??
                  'Gagal mereset kata sandi. Kode OTP mungkin sudah kedaluwarsa.',
            );
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[NutriMeal Auth] resetPasswordWithOtp err on $urlStr: $e');
          }
        }
      }

      return (
        success: false,
        message: 'Tidak dapat terhubung ke server untuk mereset kata sandi.',
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> changeCustomerPassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final targetId = _customerId;
    if (targetId == null || targetId.isEmpty)
      return {'success': false, 'message': 'Sesi login tidak valid.'};
    final payload = {'old_password': oldPassword, 'new_password': newPassword};

    for (final base in ApiConfig.candidateCustomerUrls) {
      try {
        final url = Uri.parse('$base/$targetId');
        final response = await http
            .put(
              url,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 6));

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode == 200 && data['success'] == true) {
          return {
            'success': true,
            'message': data['message'] ?? 'Kata sandi berhasil diperbarui!',
          };
        } else {
          return {
            'success': false,
            'message': data['message'] ?? 'Kata sandi saat ini tidak cocok.',
          };
        }
      } catch (e) {
        if (kDebugMode)
          print('[NutriMeal Auth] Gagal ubah password di $base: $e');
        continue;
      }
    }
    return {
      'success': false,
      'message': 'Tidak dapat terhubung ke server backend.',
    };
  }

  // =========================================================
  // UPLOAD FOTO PROFIL DARI DEVICE KE BACKEND (MySQL & /uploads)
  // =========================================================
  Future<String?> uploadProfileImage(XFile imageFile) async {
    _isLoading = true;
    notifyListeners();

    try {
      final bytes = await imageFile.readAsBytes();
      String filename = imageFile.name.isNotEmpty
          ? imageFile.name
          : 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // Pastikan ekstensi file valid agar diterima multer di backend
      final lowerName = filename.toLowerCase();
      String subType = 'jpeg';
      if (lowerName.endsWith('.png')) {
        subType = 'png';
      } else if (lowerName.endsWith('.webp')) {
        subType = 'webp';
      } else if (!lowerName.endsWith('.jpg') && !lowerName.endsWith('.jpeg')) {
        filename = '$filename.jpg';
        subType = 'jpeg';
      }

      for (final urlStr in ApiConfig.candidateUploadUrls) {
        try {
          final uri = Uri.parse(urlStr);
          if (kDebugMode)
            print(
              '[NutriMeal Auth] Mengunggah foto profil ($filename) ke: $uri',
            );

          final request = http.MultipartRequest('POST', uri);
          request.files.add(
            http.MultipartFile.fromBytes(
              'image',
              bytes,
              filename: filename,
              contentType: MediaType('image', subType),
            ),
          );

          final streamedResponse = await request.send().timeout(
            const Duration(seconds: 10),
          );
          final response = await http.Response.fromStream(streamedResponse);

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body) as Map<String, dynamic>;
            if (data['success'] == true && data['imageUrl'] != null) {
              final rawPath = data['imageUrl'].toString();
              _customerAvatarUrl = rawPath;
              _isLoading = false;
              notifyListeners();
              if (kDebugMode)
                print('[NutriMeal Auth] ✅ Upload foto profil sukses: $rawPath');
              return rawPath;
            }
          } else {
            if (kDebugMode)
              print(
                '[NutriMeal Auth] ⚠️ Upload gagal code ${response.statusCode}: ${response.body}',
              );
          }
        } catch (e) {
          if (kDebugMode)
            print('[NutriMeal Auth] Gagal upload foto di $urlStr: $e');
          continue;
        }
      }
    } catch (e) {
      if (kDebugMode) print('[NutriMeal Auth] Error uploadProfileImage: $e');
    }

    _isLoading = false;
    notifyListeners();
    return null;
  }

  Future<void> logout() async {
    _isLoggedIn = false;
    _currentUserEmail = null;
    _currentUserName = null;
    _authToken = null;
    _customerId = null;
    _selectedGoogleAccount = null;
    _backendMessage = null;
    _resetCustomerProfile(); // Bersihkan foto dan data profil akun saat keluar
    _googleSignIn.signOut().catchError((_) => null);
    // Requirement 3: Hapus semua data sensitif dari SecureStorage & idempotency checkout saat logout
    await SecureStorageService.instance.clearAllSecrets();
    try {
      await PreferencesService.instance.clearCheckoutIdempotencyState();
    } catch (_) {}
    clearErrors();
    notifyListeners();
  }
}

class RealGoogleUser {
  final String name;
  final String email;
  final String? photoUrl;

  const RealGoogleUser({
    required this.name,
    required this.email,
    this.photoUrl,
  });
}
