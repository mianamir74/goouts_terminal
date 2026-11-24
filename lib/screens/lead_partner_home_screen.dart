// LEAD PARTNER HOME — the entire app, for this audience.
//
// A Lead Partner (the driver-referral role, /lead_partners/{uid}) is NOT a
// Partner in this app's sense: no /businesses doc, so no Food/Stay/In-store
// modes make any sense for them. Per
// design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §5 they still sign in with the
// exact same phone-OTP identity as everyone else in this ecosystem ("never
// build a second login system") — they just land on a lighter, earnings-only
// screen instead of PartnerShell's mode switcher. This keeps GoOuts Partner
// as the ONE app/portal for both audiences rather than a fourth separate
// build, per that section's own framing.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'earnings_screen.dart';

class LeadPartnerHomeScreen extends StatelessWidget {
  const LeadPartnerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      appBar: AppBar(
        backgroundColor: GoOutsDarkColors.railDark,
        title: const Text('GoOuts Lead Partner'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: () => context.read<AuthService>().signOut(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: GoOutsDarkColors.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Signed in as',
                      style: TextStyle(color: Colors.white38, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(auth.user?.phoneNumber ?? '—',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // No Food/Stay/In-store mode switcher, no orders, no menu — this
            // account has no /businesses doc, this is genuinely everything
            // there is to show it. EarningsBody handles both the residual
            // card and the honest "no payout button here" contact line.
            const EarningsBody(),
          ],
        ),
      ),
    );
  }
}
