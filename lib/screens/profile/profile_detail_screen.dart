import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/constants/api_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/menu_controller.dart';
import '../../controllers/auth_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../address_screen.dart';
import '../auth/verify_email_screen.dart';
import '../bantuan_faq_screen.dart';

class ProfileDetailScreen extends StatefulWidget {
  const ProfileDetailScreen({super.key});

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen> {
  String _name = '';
  String _email = '';
  String _phone = '';
  String? _avatarUrl;
  File? _localImageFile;
  XFile? _pendingImageFile;
  bool _isSaving = false;

  // Physical & Nutrition Data — akun baru kosongan
  double _heightCm = 0.0;
  double _weightKg = 0.0;
  int _age = 0;
  List<String> _selectedAllergies = [];
  String _dietGoal = 'Belum diatur';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProfileFromBackend();
    });
  }

  void _loadProfileFromBackend() async {
    final auth = context.read<AuthController>();
    await auth.fetchCustomerProfile();
    if (!mounted) return;
    setState(() {
      _name = auth.currentUserName ?? _name;
      _email = auth.currentUserEmail ?? _email;
      if (auth.customerPhone != null && auth.customerPhone!.isNotEmpty) {
        _phone = auth.customerPhone!;
      }
      _avatarUrl = auth.customerAvatarUrl;
      _heightCm = auth.customerHeight;
      _weightKg = auth.customerWeight;
      _age = auth.customerAge;
      _selectedAllergies = List.from(auth.customerAllergies);
      _dietGoal = auth.customerDietGoal;
    });
  }

  void _showEditNameDialog() {
    final controller = TextEditingController(text: _name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Ubah Nama Lengkap',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: AppColors.textDark,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Masukkan nama lengkap',
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFF0F8A50),
                width: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isEmpty) {
                _showErrorToast('Nama lengkap tidak boleh kosong.');
                return;
              }
              final previousName = _name;
              Navigator.pop(ctx);
              final auth = context.read<AuthController>();
              final ok = await auth.updateCustomerProfile(name: newName);
              if (!mounted) return;
              if (ok) {
                setState(() => _name = auth.currentUserName ?? newName);
                _showSuccessToast('Nama profil berhasil diperbarui!');
              } else {
                setState(() => _name = previousName);
                _showErrorToast(
                  auth.generalError ??
                      'Gagal menyimpan nama profil. Periksa koneksi Anda.',
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Simpan',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPermissionSettingsDialog({
    required String title,
    required String message,
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        content: Text(
          message,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await openAppSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Buka Pengaturan',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPermissionSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E293B),
        ),
      );
  }

  Future<bool> _ensureMediaPermission(ImageSource source) async {
    if (source == ImageSource.camera) {
      final cameraStatus = await Permission.camera.request();
      if (cameraStatus.isGranted) return true;
      if (cameraStatus.isPermanentlyDenied) {
        await _showPermissionSettingsDialog(
          title: 'Izin Kamera Diperlukan',
          message:
              'Izin kamera ditolak permanen. Buka Pengaturan aplikasi untuk mengaktifkan akses kamera.',
        );
        return false;
      }
      _showPermissionSnackBar(
        'Izin kamera diperlukan untuk mengambil foto profil.',
      );
      return false;
    }

    // Galeri: coba Permission.photos (Android 13+ / iOS), fallback Permission.storage (Android <= 12)
    final photosStatus = await Permission.photos.request();
    if (photosStatus.isGranted || photosStatus.isLimited) return true;

    PermissionStatus? storageStatus;
    if (Platform.isAndroid) {
      storageStatus = await Permission.storage.request();
      if (storageStatus.isGranted) return true;
    }

    if (photosStatus.isPermanentlyDenied ||
        (storageStatus != null && storageStatus.isPermanentlyDenied)) {
      await _showPermissionSettingsDialog(
        title: 'Izin Galeri Diperlukan',
        message:
            'Izin akses foto/galeri ditolak permanen. Buka Pengaturan aplikasi untuk mengaktifkannya.',
      );
      return false;
    }

    _showPermissionSnackBar(
      'Izin akses galeri/foto diperlukan untuk memilih foto profil.',
    );
    return false;
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    try {
      final granted = await _ensureMediaPermission(source);
      if (!granted || !mounted) return;

      final picker = ImagePicker();
      final XFile? pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 88,
        preferredCameraDevice: CameraDevice.front,
      );

      if (pickedFile == null) return;

      final localFile = File(pickedFile.path);
      if (!mounted) return;

      // Tampilkan konfirmasi pratinjau lingkaran 1:1 sebelum upload
      final confirmed = await _showPhotoConfirmModal(localFile);
      if (!confirmed) return;

      if (!mounted) return;
      setState(() {
        _localImageFile = localFile;
        _pendingImageFile = pickedFile;
      });
      _showSuccessToast(
        'Foto profil dipilih. Tekan "Simpan Perubahan" untuk menyimpan.',
      );
    } catch (e) {
      if (!mounted) return;
      _showErrorToast('Gagal memproses foto: $e');
    }
  }

  Future<bool> _showPhotoConfirmModal(File imageFile) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Pratinjau Foto Profil',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Foto akan dipotong rapi menjadi lingkaran 1:1 di profil Anda',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 22),

              // Big 1:1 Circular Avatar Preview Frame
              Container(
                width: 156,
                height: 156,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFDCFCE7),
                  border: Border.all(color: const Color(0xFF86EFAC), width: 2.5),
                ),
                padding: const EdgeInsets.all(4),
                child: ClipOval(
                  child: Image.file(
                    imageFile,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    width: 148,
                    height: 148,
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Action Buttons
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(
                    Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  label: Text(
                    'Gunakan Foto Ini',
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
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Text(
                    'Pilih / Ambil Ulang',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    return result == true;
  }

  void _showAvatarPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ubah Foto Profil',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Color(0xFF64748B),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pilih foto langsung dari kamera atau galeri perangkat Anda:',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 16),

              // Opsi 1: Kamera HP / Perangkat
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Color(0xFF16A34A),
                    size: 22,
                  ),
                ),
                title: Text(
                  'Ambil Foto dari Kamera',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  'Gunakan kamera perangkat untuk memotret',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF94A3B8),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadImage(ImageSource.camera);
                },
              ),
              const SizedBox(height: 10),

              // Opsi 2: Galeri / File Explorer Perangkat
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE0F2FE),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    color: Color(0xFF0284C7),
                    size: 22,
                  ),
                ),
                title: Text(
                  'Pilih dari Galeri Perangkat',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  'Buka galeri foto atau penyimpanan perangkat',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF94A3B8),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 10),

              // Opsi 3: Hapus Foto Profil (Jika ada foto aktif)
              if ((_avatarUrl != null && _avatarUrl!.trim().isNotEmpty) ||
                  _localImageFile != null)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFFEE2E2)),
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFEE2E2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFDC2626),
                      size: 22,
                    ),
                  ),
                  title: Text(
                    'Hapus Foto Profil',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                  subtitle: Text(
                    'Gunakan inisial nama sebagai avatar',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    setState(() {
                      _localImageFile = null;
                      _pendingImageFile = null;
                      _avatarUrl = null;
                    });
                    final auth = context.read<AuthController>();
                    await auth.updateCustomerProfile(avatarUrl: '');
                    _showSuccessToast('Foto profil dihapus');
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startEmailVerificationFlow() async {
    final targetEmail = _email.trim();
    if (targetEmail.isEmpty || !targetEmail.contains('@')) {
      _showErrorToast('Masukkan alamat email yang valid terlebih dahulu.');
      return;
    }

    final auth = context.read<AuthController>();
    final sendResult = await auth.sendEmailVerification(email: targetEmail);
    if (!mounted) return;

    if (!sendResult.success) {
      _showErrorToast(sendResult.message);
      return;
    }

    _showSuccessToast(sendResult.message);
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => VerifyEmailScreen(
          email: targetEmail,
          isAccountVerification: true,
        ),
      ),
    );
    if (verified == true && mounted) {
      _loadProfileFromBackend();
    }
  }

  void _showEditEmailDialog() {
    final controller = TextEditingController(text: _email);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Ubah Alamat Email',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: AppColors.textDark,
          ),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.mail_outline_rounded,
              color: Color(0xFF64748B),
              size: 18,
            ),
            hintText: 'nama@email.com',
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFF0F8A50),
                width: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final newEmail = controller.text.trim();
              final emailValid = RegExp(
                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
              ).hasMatch(newEmail);
              if (!emailValid) {
                _showErrorToast('Masukkan format alamat email yang valid.');
                return;
              }
              final previousEmail = _email;
              Navigator.pop(ctx);
              final auth = context.read<AuthController>();
              final ok = await auth.updateCustomerProfile(email: newEmail);
              if (!mounted) return;
              if (ok) {
                final savedEmail = auth.currentUserEmail?.trim() ?? '';
                if (savedEmail.toLowerCase() == newEmail.toLowerCase()) {
                  setState(() => _email = savedEmail);
                  _showSuccessToast('Alamat email berhasil diperbarui!');
                } else {
                  setState(
                    () => _email = savedEmail.isNotEmpty
                        ? savedEmail
                        : previousEmail,
                  );
                  _showErrorToast(
                    'Alamat email belum dapat diubah saat ini. Coba lagi nanti.',
                  );
                }
              } else {
                setState(() => _email = previousEmail);
                _showErrorToast(
                  auth.generalError ??
                      'Gagal menyimpan alamat email. Periksa koneksi Anda.',
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Simpan',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditPhoneDialog() {
    final controller = TextEditingController(text: _phone);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Ubah Nomor WhatsApp (Katering)',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: AppColors.textDark,
          ),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Color(0xFF64748B),
              size: 18,
            ),
            hintText: '+62 8xx-xxxx-xxxx',
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFF0F8A50),
                width: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final newPhone = controller.text.trim();
              final digitsOnly = newPhone.replaceAll(RegExp(r'[^0-9]'), '');
              final isIndonesianWa =
                  (digitsOnly.startsWith('08') || digitsOnly.startsWith('628')) &&
                  digitsOnly.length >= 10 &&
                  digitsOnly.length <= 15;
              if (!isIndonesianWa) {
                _showErrorToast(
                  'Format nomor WhatsApp tidak valid (contoh: 081234567890 atau +6281234567890).',
                );
                return;
              }
              final previousPhone = _phone;
              Navigator.pop(ctx);
              final auth = context.read<AuthController>();
              final ok = await auth.updateCustomerProfile(phone: newPhone);
              if (!mounted) return;
              if (ok) {
                final savedPhone = auth.customerPhone?.trim() ?? '';
                setState(
                  () => _phone = savedPhone.isNotEmpty ? savedPhone : newPhone,
                );
                _showSuccessToast('Nomor WhatsApp berhasil diperbarui!');
              } else {
                setState(() => _phone = previousPhone);
                _showErrorToast(
                  auth.generalError ??
                      'Gagal menyimpan nomor WhatsApp. Periksa koneksi Anda.',
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Simpan',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    bool obscureOld = true;
    bool obscureNew = true;
    final oldPassController = TextEditingController();
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Ubah Kata Sandi',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: AppColors.textDark,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: oldPassController,
                      obscureText: obscureOld,
                      decoration: InputDecoration(
                        labelText: 'Kata Sandi Saat Ini',
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureOld
                                ? Icons.visibility_off
                                : Icons.visibility,
                            size: 18,
                          ),
                          onPressed: () =>
                              setDialogState(() => obscureOld = !obscureOld),
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newPassController,
                      obscureText: obscureNew,
                      decoration: InputDecoration(
                        labelText: 'Kata Sandi Baru',
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureNew
                                ? Icons.visibility_off
                                : Icons.visibility,
                            size: 18,
                          ),
                          onPressed: () =>
                              setDialogState(() => obscureNew = !obscureNew),
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPassController,
                      obscureText: obscureNew,
                      decoration: const InputDecoration(
                        labelText: 'Konfirmasi Sandi Baru',
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (newPassController.text.trim().length < 6) {
                      _showErrorToast('Kata sandi baru minimal 6 karakter!');
                      return;
                    }
                    if (newPassController.text != confirmPassController.text) {
                      _showErrorToast('Konfirmasi kata sandi tidak cocok!');
                      return;
                    }
                    final auth = context.read<AuthController>();
                    Navigator.pop(ctx);
                    final res = await auth.changeCustomerPassword(
                      oldPassword: oldPassController.text.trim(),
                      newPassword: newPassController.text.trim(),
                    );
                    if (res['success'] == true) {
                      _showSuccessToast(
                        res['message'] ?? 'Kata sandi berhasil diperbarui!',
                      );
                    } else {
                      _showErrorToast(
                        res['message'] ?? 'Kata sandi saat ini tidak cocok.',
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F8A50),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Perbarui',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showSuccessToast(String message) {
    if (!mounted) return;
    CenterFeedbackToast.showSuccess(context, message: message);
  }

  void _showErrorToast(String message) {
    if (!mounted) return;
    CenterFeedbackToast.showError(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Header with soft mint background matching Image 2
            _buildHeader(context),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: Column(
                  children: [
                    // 1. Avatar & Name (Interactive edit)
                    _buildAvatarSection(),
                    const SizedBox(height: 16),

                    // 2. Kontak & Akun Section Card (Interactive fields)
                    _buildContactSection(),
                    const SizedBox(height: 16),

                    // 4. Keamanan Akun Section Card (Interactive password & 2FA)
                    _buildSecuritySection(),
                    const SizedBox(height: 20),

                    // 5. Action Buttons
                    _buildActionButtons(context),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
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
            onTap: () => Navigator.pop(context),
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
              'Informasi Pribadi',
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

  Widget _buildAvatarSection() {
    return Column(
      children: [
        GestureDetector(
          onTap: _showAvatarPickerSheet,
          child: SizedBox(
            width: 110,
            height: 110,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                // Pure white circular frame + razor-sharp circular avatar (no shadow)
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: ClipOval(
                    child: Container(
                      color: const Color(0xFFF1F5F9),
                      child: _buildAvatarImageContent(),
                    ),
                  ),
                ),
                // 3. Camera badge button anchored cleanly at bottom-right
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F8A50),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _showEditNameDialog,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _name,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.edit_outlined,
                color: Color(0xFF0F8A50),
                size: 16,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAvatarImageContent() {
    // 1. Tampilkan file lokal segera setelah kamera/galeri memilih foto
    if (_localImageFile != null && _localImageFile!.existsSync()) {
      return Image.file(
        _localImageFile!,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
      );
    }

    // 2. Tampilkan URL foto dari server jika tersedia
    if (_avatarUrl != null && _avatarUrl!.trim().isNotEmpty) {
      final resolvedUrl = ApiConfig.resolveImageUrl(_avatarUrl);
      return Image.network(
        resolvedUrl,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: const Color(0xFFDCFCE7),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF0F8A50),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => _buildAvatarPlaceholder(),
      );
    }

    // 3. Fallback jika belum ada foto
    return _buildAvatarPlaceholder();
  }

  Widget _buildAvatarPlaceholder() {
    final initial = _name.trim().isNotEmpty
        ? _name.trim()[0].toUpperCase()
        : '';
    return Container(
      color: const Color(0xFFDCFCE7),
      alignment: Alignment.center,
      child: initial.isNotEmpty
          ? Text(
              initial,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F8A50),
              ),
            )
          : const Icon(
              Icons.person_rounded,
              color: Color(0xFF16A34A),
              size: 44,
            ),
    );
  }

  Widget _buildContactSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F8A50),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_box_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Kontak & Akun',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Alamat Email
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Alamat Email',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
              GestureDetector(
                onTap: _showEditEmailDialog,
                child: Text(
                  'Ubah',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F8A50),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: _showEditEmailDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.mail_outline_rounded,
                    color: Color(0xFF64748B),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _email,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final isVerified = context
                          .watch<AuthController>()
                          .isEmailVerified;
                      return GestureDetector(
                        onTap: isVerified ? null : _startEmailVerificationFlow,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isVerified
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(8),
                            border: isVerified
                                ? null
                                : Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isVerified
                                    ? Icons.check_rounded
                                    : Icons.mark_email_unread_outlined,
                                color: isVerified
                                    ? const Color(0xFF166534)
                                    : const Color(0xFFB45309),
                                size: 12,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                isVerified ? 'Terverifikasi' : 'Verifikasi',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: isVerified
                                      ? const Color(0xFF166534)
                                      : const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Nomor WhatsApp (Katering)
          Text(
            'Nomor WhatsApp (Katering)',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: _showEditPhoneDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Color(0xFF64748B),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _phone.isNotEmpty
                          ? _phone
                          : 'Belum diisi (Wajib untuk katering)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _phone.isNotEmpty
                            ? AppColors.textDark
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                  Text(
                    _phone.isNotEmpty ? 'Ganti' : 'Isi Nomor',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F8A50),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Alamat Pengiriman Utama
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Alamat Pengiriman Utama',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
              GestureDetector(
                onTap: () {
                  final controller = context.read<NutriMealMenuController>();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddressFormScreen(
                        mode: AddressFormMode.edit,
                        address: controller.deliveryAddress,
                      ),
                    ),
                  ).then((_) => setState(() {}));
                },
                child: Text(
                  'Ubah Alamat',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F8A50),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Consumer<NutriMealMenuController>(
            builder: (context, controller, child) {
              final addr = controller.deliveryAddress;
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddressFormScreen(
                        mode: AddressFormMode.edit,
                        address: addr,
                      ),
                    ),
                  ).then((_) => setState(() {}));
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFF0F8A50),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (addr.label.isNotEmpty &&
                                      !addr.label.contains('Senopati'))
                                  ? addr.label
                                  : (addr.fullAddress.isNotEmpty &&
                                            !addr.fullAddress.contains(
                                              'Belum ada alamat',
                                            )
                                        ? 'Alamat Pengiriman'
                                        : 'Belum Ada Alamat Pengiriman'),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color:
                                    (addr.fullAddress.isNotEmpty &&
                                        !addr.fullAddress.contains(
                                          'Belum ada alamat',
                                        ))
                                    ? AppColors.textDark
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              addr.fullAddress.isNotEmpty &&
                                      !addr.fullAddress.contains('Senopati')
                                  ? addr.fullAddress
                                  : 'Belum ada alamat pengiriman. Silakan tambah alamat Anda.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                color:
                                    (addr.fullAddress.isNotEmpty &&
                                        !addr.fullAddress.contains(
                                          'Senopati',
                                        ) &&
                                        !addr.fullAddress.contains(
                                          'Belum ada alamat',
                                        ))
                                    ? const Color(0xFF64748B)
                                    : const Color(0xFF94A3B8),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF94A3B8),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSecuritySection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F8A50),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.security_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Keamanan Akun',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Kata Sandi (Interactive modal)
          GestureDetector(
            onTap: _showChangePasswordDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: Color(0xFF64748B),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kata Sandi',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        Text(
                          '****',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      'Ubah Sandi',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F8A50),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        // Button 1: Simpan Perubahan (Commit ke Backend Express & MySQL)
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _isSaving
                ? null
                : () async {
                    setState(() => _isSaving = true);
                    final auth = context.read<AuthController>();
                    if (_pendingImageFile != null) {
                      final uploadedUrl = await auth.uploadProfileImage(
                        _pendingImageFile!,
                      );
                      if (!context.mounted) return;
                      if (uploadedUrl == null) {
                        setState(() => _isSaving = false);
                        _showErrorToast(
                          'Gagal mengunggah foto profil. Periksa koneksi Anda.',
                        );
                        return;
                      }
                      _avatarUrl = uploadedUrl;
                      _pendingImageFile = null;
                    }
                    final ok = await auth.updateCustomerProfile(
                      name: _name,
                      email: _email,
                      phone: _phone,
                      avatarUrl: _avatarUrl,
                      heightCm: _heightCm,
                      weightKg: _weightKg,
                      age: _age,
                      allergies: _selectedAllergies,
                      dietaryGoals: _dietGoal,
                    );
                    if (!context.mounted) return;
                    setState(() => _isSaving = false);
                    if (ok) {
                      CenterFeedbackToast.showSuccess(
                        context,
                        message: 'Semua informasi pribadi berhasil disimpan!',
                      );
                      Navigator.pop(context);
                    } else {
                      _showErrorToast(
                        auth.generalError ??
                            'Gagal menyimpan perubahan ke server. Periksa koneksi.',
                      );
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F8A50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Simpan Perubahan',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 10),

        // Button 2: Pusat Bantuan & FAQ >
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BantuanFaqScreen()),
              );
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.help_outline_rounded,
                  size: 16,
                  color: Color(0xFF475569),
                ),
                const SizedBox(width: 6),
                Text(
                  'Pusat Bantuan & FAQ',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF475569),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: Color(0xFF475569),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Footer: Keluar dari Akun • Hapus Akun
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Keluar dari Akun?'),
                    content: const Text(
                      'Apakah Anda yakin ingin keluar dari sesi aplikasi?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.of(
                            context,
                          ).pushNamedAndRemoveUntil('/login', (route) => false);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                        ),
                        child: const Text(
                          'Keluar',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
              child: Row(
                children: [
                  const Icon(
                    Icons.logout_rounded,
                    color: Color(0xFFEF4444),
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Keluar dari Akun',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFEF4444),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Container(
                width: 3.5,
                height: 3.5,
                decoration: const BoxDecoration(
                  color: Color(0xFFCBD5E1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Hapus Akun'),
                    content: const Text(
                      'Akun dan seluruh riwayat langganan Anda akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                        ),
                        child: const Text(
                          'Hapus Akun',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
              child: Text(
                'Hapus Akun',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
