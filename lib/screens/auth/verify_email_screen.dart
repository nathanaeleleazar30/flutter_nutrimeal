import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/widgets/center_feedback_toast.dart';
import '../../widgets/custom_button.dart';
import 'reset_password_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  final bool isAccountVerification;
  final bool isForgotPassword;

  const VerifyEmailScreen({
    super.key,
    this.email = 'aurelrelianrachmad@student.ub.ac.id',
    this.isAccountVerification = false,
    this.isForgotPassword = false,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final List<TextEditingController> _controllers = List.generate(
    4,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(4, (_) => FocusNode());
  bool _isLoading = false;
  bool _isResending = false;

  @override
  void dispose() {
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    final otp = _controllers.map((c) => c.text).join();
    if (otp.length < 4) {
      CenterFeedbackToast.showError(
        context,
        message: 'Harap masukkan 4 digit kode verifikasi',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    if (widget.isAccountVerification) {
      final auth = context.read<AuthController>();
      final result = await auth.verifyEmailOtp(email: widget.email, otp: otp);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      if (result.success) {
        CenterFeedbackToast.showSuccess(context, message: result.message);
        Navigator.pop(context, true);
      } else {
        CenterFeedbackToast.showError(context, message: result.message);
      }
      return;
    }

    // Mode Lupa Password / Reset Kata Sandi: verifikasi OTP asli ke backend
    final auth = context.read<AuthController>();
    final result = await auth.verifyForgotPasswordOtp(
      email: widget.email,
      otp: otp,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
    if (result.success) {
      CenterFeedbackToast.showSuccess(
        context,
        message: 'OTP terverifikasi! Silakan buat kata sandi baru.',
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ResetPasswordScreen(
            email: widget.email,
            otp: otp,
            resetToken: result.resetToken,
          ),
        ),
      );
    } else {
      CenterFeedbackToast.showError(context, message: result.message);
    }
  }

  Future<void> _handleResendOtp() async {
    if (_isResending) return;
    setState(() => _isResending = true);
    final auth = context.read<AuthController>();
    final result = widget.isAccountVerification
        ? await auth.sendEmailVerification(email: widget.email)
        : await auth.sendForgotPasswordOtp(email: widget.email);
    if (!mounted) return;
    setState(() => _isResending = false);
    if (result.success) {
      CenterFeedbackToast.showSuccess(context, message: result.message);
    } else {
      CenterFeedbackToast.showError(context, message: result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            // Advanced UI: CustomScrollView with Slivers
            CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 20,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 70),

                        // Center Mail Green Circle
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreen,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryGreen.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.mail_outline_rounded,
                            size: 46,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Title
                        Text(
                          'Periksa Email Anda',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.loginTitle.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Subtitle
                        Text(
                          'kami mengirim kode verifikasi ke:',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.screenSubtitle,
                        ),
                        const SizedBox(height: 4),

                        // Target Email
                        Text(
                          widget.email.isNotEmpty
                              ? widget.email
                              : 'aurelrelianrachmad@student.ub.ac.id',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.inputText.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Advanced UI: GridView for 4 OTP Digit Boxes
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: GridView.count(
                            crossAxisCount: 4,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: List.generate(4, (index) {
                              return Container(
                                decoration: BoxDecoration(
                                  color: AppColors.otpBoxBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _controllers[index].text.isNotEmpty
                                        ? AppColors.primaryGreen
                                        : AppColors.otpBoxBorder,
                                    width: 1.4,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: TextField(
                                  controller: _controllers[index],
                                  focusNode: _focusNodes[index],
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  maxLength: 1,
                                  style: AppTextStyles.otpDigit,
                                  cursorColor: AppColors.primaryGreen,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    counterText: '',
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                    isDense: true,
                                  ),
                                  onChanged: (value) {
                                    setState(() {});
                                    if (value.isNotEmpty) {
                                      if (index < 3) {
                                        _focusNodes[index + 1].requestFocus();
                                      } else {
                                        _focusNodes[index].unfocus();
                                        _handleConfirm();
                                      }
                                    } else {
                                      if (index > 0) {
                                        _focusNodes[index - 1].requestFocus();
                                      }
                                    }
                                  },
                                ),
                              );
                            }),
                          ),
                        ),
                        const SizedBox(height: 36),

                        // Konfirmasi Button
                        _isLoading
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primaryGreen,
                                ),
                              )
                            : CustomButton(
                                text: 'KONFIRMASI',
                                showArrow: false,
                                onPressed: _handleConfirm,
                              ),

                        if (widget.isAccountVerification) ...[
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: _isResending ? null : _handleResendOtp,
                            child: Text(
                              _isResending
                                  ? 'Mengirim ulang...'
                                  : 'Kirim ulang kode verifikasi',
                              style: AppTextStyles.inputText.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Top Circular Back Button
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
