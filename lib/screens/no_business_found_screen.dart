import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

/// Shown when a signed-in phone number owns no /businesses doc with
/// status == 'verified'. Per the task's explicit rule: this must be a
/// clear message with a way to go back, never a crash or a blank screen.
class NoBusinessFoundScreen extends StatelessWidget {
  const NoBusinessFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: GoOutsDarkColors.warning.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.storefront_outlined,
                      color: GoOutsDarkColors.warning, size: 34),
                ),
                const SizedBox(height: 24),
                const Text(
                  'No verified GoOuts Partner account found for this number',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Apply to become a GoOuts partner from the GoOuts app '
                  'first — open the app, go to Profile, then Become a '
                  'Partner. An admin reviews and approves every application '
                  'before it can sign in here.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: Colors.white60, fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GoOutsDarkColors.brand,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => context.read<AuthService>().signOut(),
                    child: const Text('Go back',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
