import 'package:flutter/material.dart';

import 'login_page.dart';
import 'onboarding_page.dart';

/// What a signed-out visitor sees: the onboarding first, then the login page.
/// Created afresh whenever the user is signed out, so the onboarding shows again after a logout.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _onboarded = false;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 300),
    child: _onboarded
        ? const LoginPage(key: ValueKey('login'))
        : OnboardingPage(key: const ValueKey('onboarding'), onDone: () => setState(() => _onboarded = true)),
  );
}
