import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/nutri_meal_logo.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String email;
  final String otp;
  final String? resetToken;

  const ResetPasswordScreen({
    super.key,
    required this.email,
    required this.otp,
    this.resetToken,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (newPassword.length < 8) {
      setState(() {
        _localError = 'Kata sandi baru minimal harus 8 karakter.';
      });
      return;
    }

    if (newPassword != confirmPassword) {
      setState(() {
        _localError = 'Konfirmasi kata sandi tidak cocok.';
      });
      return;
    }

    setState(() => _localError = null);

    final auth = context.read<AuthController>();
    final res = await auth.resetPasswordWithOtp(
      email: widget.email,
      otp: widget.otp,
      newPassword: newPassword,
      resetToken: widget.resetToken,
    );

    if (!mounted) return;

    if (res.success) {
      CenterFeedbackToast.showSuccess(context, message: res.message);
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    } else {
      setState(() => _localError = res.message);
      CenterFeedbackToast.showError(context, message: res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthController>().isLoading;

    return Scaffold(
      backgroundColor: AppColors.mintBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const SizedBox(height: 60),
                const Center(
                  child: Hero(tag: 'nutrimeal-logo', child: NutriMealLogo()),
                ),
                const SizedBox(height: 36),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(32),
                        topRight: Radius.circular(32),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Buat Kata Sandi Baru',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Masukkan kata sandi baru untuk akun ${widget.email}. Minimal 8 karakter.',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 24),

                          CustomTextField(
                            label: 'Kata Sandi Baru',
                            hintText: 'Minimal 8 karakter',
                            controller: _newPasswordController,
                            obscureText: true,
                            enablePasswordToggle: true,
                            textInputAction: TextInputAction.next,
                            onChanged: (_) {
                              if (_localError != null) {
                                setState(() => _localError = null);
                              }
                            },
                          ),
                          const SizedBox(height: 16),

                          CustomTextField(
                            label: 'Konfirmasi Kata Sandi',
                            hintText: 'Ulangi kata sandi baru',
                            controller: _confirmPasswordController,
                            obscureText: true,
                            enablePasswordToggle: true,
                            textInputAction: TextInputAction.done,
                            errorText: _localError,
                            onChanged: (_) {
                              if (_localError != null) {
                                setState(() => _localError = null);
                              }
                            },
                            onSubmitted: (_) => _handleReset(),
                          ),

                          const SizedBox(height: 28),
                          isLoading
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.primaryGreen,
                                  ),
                                )
                              : CustomButton(
                                  text: 'SIMPAN KATA SANDI',
                                  showArrow: true,
                                  onPressed: _handleReset,
                                ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              top: 12,
              left: 16,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD1D5DB),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
