import 'package:flutter/material.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

class AuthGate extends StatefulWidget {
  final bool initialSignUp;

  const AuthGate({super.key, this.initialSignUp = false});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late bool _showSignUp;

  @override
  void initState() {
    super.initState();
    _showSignUp = widget.initialSignUp;
  }

  @override
  Widget build(BuildContext context) {
    if (_showSignUp) {
      return SignUpScreen(
        onSwitchToLogin: () => setState(() => _showSignUp = false),
      );
    }
    return LoginScreen(
      onSwitchToSignUp: () => setState(() => _showSignUp = true),
    );
  }
}
