// SUPERSEDED 11 September 2026.
//
// GoOuts Partner's sign-in is now phone-OTP, the same identity goouts_app
// uses — see partner_login_screen.dart, wired from main.dart via
// auth_gate.dart. This screen's old email/password form called
// AuthService.signIn(email, password) and AuthService.sendPasswordReset(),
// both of which were removed when goouts_partner_core's AuthService was
// rewritten for phone auth (see that file's header for why).
//
// Kept only as a historical marker — nothing imports this file anymore
// (checked: only main.dart did, and that import was removed in the same
// pass). Safe to delete in a future cleanup once that's re-confirmed.
import 'package:flutter/material.dart';

class PairingScreen extends StatelessWidget {
  const PairingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This screen is no longer used. '
            'See partner_login_screen.dart and auth_gate.dart.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
