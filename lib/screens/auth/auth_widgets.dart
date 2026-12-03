import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/streak_service.dart';

class AuthPalette {
  static const Color surface = Color(0xFF10141A);
  static const Color containerLowest = Color(0xFF0A0E14);
  static const Color container = Color(0xFF1C2026);
  static const Color containerHigh = Color(0xFF262A31);
  static const Color containerHighest = Color(0xFF31353C);
  static const Color outlineVariant = Color(0xFF2D3137);
  static const Color onSurface = Color(0xFFDFE2EB);
  static const Color onSurfaceVariant = Color(0xFFA8ABB3);
  static const Color brandOrange = Color(0xFFF97316);
  static const Color brandEmerald = Color(0xFF10B981);
  static const Color darkErrorContainer = Color(0xFF93000A);
  static const Color darkError = Color(0xFFFFB4AB);
}

class AuthBrandHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const AuthBrandHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AuthPalette.containerHigh,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AuthPalette.outlineVariant, width: 1),
          ),
          child: const Center(
            child: Icon(
              Icons.local_fire_department_rounded,
              color: AuthPalette.brandOrange,
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AuthPalette.onSurface,
            fontSize: 28,
            height: 34 / 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.25,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AuthPalette.onSurfaceVariant,
            fontSize: 14,
            height: 20 / 14,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class AuthErrorBanner extends StatelessWidget {
  final String message;

  const AuthErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AuthPalette.darkErrorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AuthPalette.darkError.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline_rounded,
              color: AuthPalette.darkError,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AuthPalette.darkError,
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthInputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData prefixIcon;
  final bool obscureText;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final Widget? trailingLabel;
  final Widget? suffixAction;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;
  final Iterable<String>? autofillHints;

  const AuthInputField({
    super.key,
    required this.controller,
    required this.label,
    required this.hintText,
    required this.prefixIcon,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.trailingLabel,
    this.suffixAction,
    this.validator,
    this.onFieldSubmitted,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AuthPalette.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
              ),
            ),
            ?trailingLabel,
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          onFieldSubmitted: onFieldSubmitted,
          autofillHints: autofillHints,
          style: const TextStyle(
            color: AuthPalette.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(
              color: AuthPalette.onSurfaceVariant,
              fontSize: 14,
            ),
            filled: true,
            fillColor: AuthPalette.containerLowest,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            prefixIcon: Icon(
              prefixIcon,
              color: AuthPalette.onSurfaceVariant,
              size: 18,
            ),
            suffixIcon: suffixAction,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: AuthPalette.outlineVariant, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: AuthPalette.brandOrange, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: AuthPalette.darkError, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: AuthPalette.darkError, width: 1.5),
            ),
            errorStyle: const TextStyle(
              color: AuthPalette.darkError,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;

  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthPalette.brandOrange,
          disabledBackgroundColor:
              AuthPalette.brandOrange.withValues(alpha: 0.6),
          foregroundColor: AuthPalette.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AuthPalette.surface,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  color: AuthPalette.surface,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
      ),
    );
  }
}

class AuthDivider extends StatelessWidget {
  final String text;

  const AuthDivider({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Divider(color: AuthPalette.outlineVariant, height: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            text,
            style: const TextStyle(
              color: AuthPalette.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const Expanded(
          child: Divider(color: AuthPalette.outlineVariant, height: 1),
        ),
      ],
    );
  }
}

class GoogleContinueButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const GoogleContinueButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AuthPalette.containerHigh,
          foregroundColor: AuthPalette.onSurface,
          side: const BorderSide(color: AuthPalette.outlineVariant, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            const SizedBox(width: 10),
            const Text(
              'Continue with Google',
              style: TextStyle(
                color: AuthPalette.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.44;
    final stroke = size.width * 0.2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    canvas.drawArc(rect, -2.5, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, 2.35, 1.45, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, 0.72, 1.65, false, arcPaint(const Color(0xFF34A853)));
    // Blue right arc + crossbar
    canvas.drawArc(rect, -0.1, 0.92, false, arcPaint(const Color(0xFF4285F4)));
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(
      Offset(center.dx, center.dy + stroke * 0.05),
      Offset(center.dx + radius, center.dy + stroke * 0.05),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Interactive server URL configuration dialog for pointing Android/Web clients at local LAN or cloud URL.
Future<void> showServerConfigDialog(BuildContext context) async {
  final current = await ApiClient().getBaseUrl();
  if (!context.mounted) return;
  final controller = TextEditingController(text: current);

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: AuthPalette.container,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AuthPalette.outlineVariant),
        ),
        title: const Text(
          'Maxxi Cloud Server URL',
          style: TextStyle(
            color: AuthPalette.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Default: ${ApiClient().defaultBaseUrl}\nUse your computer LAN IP (e.g., http://192.168.1.10:4000) on a physical device.',
              style: const TextStyle(
                color: AuthPalette.onSurfaceVariant,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              style: const TextStyle(color: AuthPalette.onSurface, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'http://10.0.2.2:4000',
                hintStyle: const TextStyle(color: AuthPalette.onSurfaceVariant),
                filled: true,
                fillColor: AuthPalette.containerLowest,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AuthPalette.outlineVariant),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AuthPalette.brandOrange),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await ApiClient().setBaseUrlOverride(null);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text(
              'Reset Default',
              style: TextStyle(color: AuthPalette.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AuthPalette.brandOrange,
              foregroundColor: AuthPalette.surface,
            ),
            onPressed: () async {
              await ApiClient().setBaseUrlOverride(controller.text);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      );
    },
  );
}

/// Interactive Forgot / Reset Password flow backed by `/api/auth/forgot-password` and `/api/auth/reset-password`.
Future<void> showForgotPasswordDialog(
  BuildContext context, {
  String initialEmail = '',
}) async {
  final authService = context.read<AuthService>();
  final emailCtrl = TextEditingController(text: initialEmail);
  final codeCtrl = TextEditingController();
  final newPwCtrl = TextEditingController();

  bool codeRequested = false;
  bool loading = false;
  String? errorMsg;
  String? infoMsg;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: AuthPalette.container,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AuthPalette.outlineVariant),
            ),
            title: const Text(
              'Reset Password',
              style: TextStyle(
                color: AuthPalette.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    codeRequested
                        ? 'Enter the 6-digit reset code from the Maxxi server log / email and choose a new password.'
                        : 'Enter your Maxxi account email to receive a 6-digit reset code.',
                    style: const TextStyle(
                      color: AuthPalette.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 12),
                    AuthErrorBanner(message: errorMsg!),
                  ],
                  if (infoMsg != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AuthPalette.brandEmerald.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AuthPalette.brandEmerald.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        infoMsg!,
                        style: const TextStyle(
                          color: AuthPalette.brandEmerald,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    enabled: !codeRequested,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: AuthPalette.onSurface, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Email',
                      labelStyle: const TextStyle(color: AuthPalette.onSurfaceVariant),
                      hintText: 'alex@maxxi.fit',
                      hintStyle: const TextStyle(color: AuthPalette.onSurfaceVariant),
                      filled: true,
                      fillColor: AuthPalette.containerLowest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  if (codeRequested) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: codeCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: const TextStyle(color: AuthPalette.onSurface, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: '6-digit code',
                        labelStyle: const TextStyle(color: AuthPalette.onSurfaceVariant),
                        filled: true,
                        fillColor: AuthPalette.containerLowest,
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newPwCtrl,
                      obscureText: true,
                      style: const TextStyle(color: AuthPalette.onSurface, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'New password (min 8 chars)',
                        labelStyle: const TextStyle(color: AuthPalette.onSurfaceVariant),
                        filled: true,
                        fillColor: AuthPalette.containerLowest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: loading ? null : () => Navigator.of(ctx).pop(),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AuthPalette.onSurfaceVariant),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuthPalette.brandOrange,
                  foregroundColor: AuthPalette.surface,
                ),
                onPressed: loading
                    ? null
                    : () async {
                        setState(() {
                          loading = true;
                          errorMsg = null;
                        });
                        try {
                          if (!codeRequested) {
                            final msg = await authService
                                .requestPasswordReset(emailCtrl.text);
                            setState(() {
                              codeRequested = true;
                              infoMsg = msg;
                            });
                          } else {
                            final msg = await authService.confirmPasswordReset(
                              email: emailCtrl.text,
                              code: codeCtrl.text,
                              newPassword: newPwCtrl.text,
                            );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AuthPalette.brandEmerald,
                                  content: Text(
                                    msg,
                                    style: const TextStyle(
                                      color: AuthPalette.surface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              );
                            }
                          }
                        } catch (e) {
                          setState(() => errorMsg = e.toString());
                        } finally {
                          if (ctx.mounted) {
                            setState(() => loading = false);
                          }
                        }
                      },
                child: Text(
                  loading
                      ? 'Please wait...'
                      : (codeRequested ? 'Update Password' : 'Send Code'),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Handles "Continue with Google" CTA cleanly without static dead links or auth bypasses.
Future<void> handleGoogleSignInAction(BuildContext context) async {
  if (AppConstants.googleServerClientId.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuthPalette.container,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AuthPalette.outlineVariant),
        ),
        title: const Text(
          'Google Sign-In Setup',
          style: TextStyle(
            color: AuthPalette.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        content: const Text(
          'Google OAuth requires a configured Google Client ID (--dart-define=GOOGLE_CLIENT_ID and matching backend GOOGLE_CLIENT_ID) to verify your Google identity token. Please sign in or create an account with email and password.',
          style: TextStyle(
            color: AuthPalette.onSurfaceVariant,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AuthPalette.brandOrange,
              foregroundColor: AuthPalette.surface,
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
    return;
  }

  final tokenCtrl = TextEditingController();
  final authService = context.read<AuthService>();
  final streakService = context.read<StreakService>();
  String? errorMsg;
  bool loading = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: AuthPalette.container,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AuthPalette.outlineVariant),
        ),
        title: const Text(
          'Continue with Google',
          style: TextStyle(color: AuthPalette.onSurface, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (errorMsg != null) ...[
              AuthErrorBanner(message: errorMsg!),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: tokenCtrl,
              style: const TextStyle(color: AuthPalette.onSurface, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Google ID Token',
                labelStyle: const TextStyle(color: AuthPalette.onSurfaceVariant),
                filled: true,
                fillColor: AuthPalette.containerLowest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: loading ? null : () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AuthPalette.brandOrange,
              foregroundColor: AuthPalette.surface,
            ),
            onPressed: loading
                ? null
                : () async {
                    setState(() {
                      loading = true;
                      errorMsg = null;
                    });
                    try {
                      await authService.signInWithGoogleToken(
                        idToken: tokenCtrl.text.trim(),
                        streakService: streakService,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      setState(() => errorMsg = e.toString());
                    } finally {
                      if (ctx.mounted) setState(() => loading = false);
                    }
                  },
            child: const Text('Verify'),
          ),
        ],
      ),
    ),
  );
}
