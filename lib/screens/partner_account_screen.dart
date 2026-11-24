// SHARED ACCOUNT SCREEN — one copy, per
// design/BUSINESS_ROLE_ARCHITECTURE.md §3 ("account, earnings, payouts,
// settings, support ... SHARED, ONE COPY, not duplicated per mode").
//
// ⚠ UPDATED 11 September 2026: a read-only Earnings view now exists (see
// earnings_screen.dart), added per design/PARTNER_ECOSYSTEM_ARCHITECTURE.md
// §5 ("Partner/Lead Partner payout-view portal (read-only balances, no
// payout button)"). Payout itself and general support are still NOT built
// here — no payout logic is ever built client-side, GoOuts is a technology
// provider, not a payments holder, and any payout stays a manual,
// admin-approved process outside this app.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'stay_pin_gate_screen.dart';
import 'earnings_screen.dart';

class PartnerAccountScreen extends StatelessWidget {
  const PartnerAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final business = auth.businessData ?? const <String, dynamic>{};
    final lines = auth.lines;

    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      appBar: AppBar(
        backgroundColor: GoOutsDarkColors.railDark,
        title: const Text('Account'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: GoOutsDarkColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(auth.businessName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                  (business['legalName'] as String?) ?? '',
                  style: const TextStyle(color: Colors.white38, fontSize: 13),
                ),
                const SizedBox(height: 16),
                _row(Icons.phone_outlined, 'Owner contact',
                    auth.user?.phoneNumber ?? '—'),
                const SizedBox(height: 10),
                _row(Icons.category_outlined, 'Lines enabled',
                    lines.isEmpty ? '—' : lines.join(', ')),
                const SizedBox(height: 10),
                _row(Icons.verified_outlined, 'Status',
                    (business['status'] as String?) ?? '—'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Material(
            color: GoOutsDarkColors.surface,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EarningsScreen()),
              ),
              child: const Padding(
                padding: EdgeInsets.all(18),
                child: Row(
                  children: [
                    Icon(Icons.savings_outlined,
                        color: GoOutsDarkColors.brand, size: 20),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Earnings',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600)),
                          SizedBox(height: 2),
                          Text(
                            'View your commission rate and (if you also '
                            'have a Lead Partner account) your residual '
                            'balance. Read-only — no payout here.',
                            style: TextStyle(
                                color: Colors.white38, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.white38),
                  ],
                ),
              ),
            ),
          ),
          if (lines.contains('stay')) ...[
            const SizedBox(height: 12),
            Material(
              color: GoOutsDarkColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StayPinGateScreen(
                      forceSetNew: true,
                      onUnlocked: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline,
                          color: GoOutsDarkColors.brand, size: 20),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Stay-mode PIN',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600)),
                            SizedBox(height: 2),
                            Text(
                              'Set or change the PIN required to open Stay '
                              'mode on this shared tablet.',
                              style: TextStyle(
                                  color: Colors.white38, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: Colors.white38),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: GoOutsDarkColors.surface.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Payouts and general support are not available in this app '
              'yet — flagged as future work, not built here. For payout, '
              'see the Earnings screen above.',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: GoOutsDarkColors.danger.withValues(alpha: 0.12),
                foregroundColor: GoOutsDarkColors.danger,
                elevation: 0,
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: () => context.read<AuthService>().signOut(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white38, size: 18),
        const SizedBox(width: 10),
        Text('$label: ', style: const TextStyle(color: Colors.white38, fontSize: 13)),
        Expanded(
          child: Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
