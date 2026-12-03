import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/streak_service.dart';
import 'auth_widgets.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback? onSwitchToSignUp;

  const LoginScreen({super.key, this.onSwitchToSignUp});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      final authService = context.read<AuthService>();
      final streakService = context.read<StreakService>();
      await authService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        streakService: streakService,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthPalette.surface,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthBrandHeader(
                        title: 'Welcome back',
                        subtitle: 'Sign in to keep your Maxxi streak alive.',
                      ),
                      const SizedBox(height: 24),

                      // Auth Card
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AuthPalette.container,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AuthPalette.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_errorMessage != null) ...[
                                AuthErrorBanner(message: _errorMessage!),
                                const SizedBox(height: 16),
                              ],

                              AuthInputField(
                                controller: _emailController,
                                label: 'Email',
                                hintText: 'alex@maxxi.fit',
                                prefixIcon: Icons.mail_outline_rounded,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                validator: (value) {
                                  final v = (value ?? '').trim();
                                  if (v.isEmpty) {
                                    return 'Please enter your email.';
                                  }
                                  if (!_emailRegex.hasMatch(v)) {
                                    return 'Please enter a valid email address.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),

                              AuthInputField(
                                controller: _passwordController,
                                label: 'Password',
                                hintText: 'Enter your password',
                                prefixIcon: Icons.lock_outline_rounded,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                trailingLabel: GestureDetector(
                                  onTap: () => showForgotPasswordDialog(
                                    context,
                                    initialEmail: _emailController.text.trim(),
                                  ),
                                  child: const Text(
                                    'Forgot password?',
                                    style: TextStyle(
                                      color: AuthPalette.brandOrange,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                suffixAction: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: AuthPalette.onSurfaceVariant,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '').isEmpty) {
                                    return 'Please enter your password.';
                                  }
                                  return null;
                                },
                                onFieldSubmitted: (_) => _submitLogin(),
                              ),
                              const SizedBox(height: 16),

                              AuthPrimaryButton(
                                label: 'Log In',
                                isLoading: _isSubmitting,
                                onPressed: _submitLogin,
                              ),
                              const SizedBox(height: 18),

                              const AuthDivider(text: 'or continue with'),
                              const SizedBox(height: 18),

                              GoogleContinueButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => handleGoogleSignInAction(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Footer Cross-link
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'New to Maxxi? ',
                            style: TextStyle(
                              color: AuthPalette.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              if (widget.onSwitchToSignUp != null) {
                                widget.onSwitchToSignUp!();
                                return;
                              }
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => const SignUpScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              'Create an account',
                              style: TextStyle(
                                color: AuthPalette.brandOrange,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Discreet Server Endpoint Config trigger
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Server connection settings',
                onPressed: () => showServerConfigDialog(context),
                icon: const Icon(
                  Icons.cloud_outlined,
                  color: AuthPalette.onSurfaceVariant,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
