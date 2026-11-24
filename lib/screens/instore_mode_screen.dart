// IN-STORE MODE — minimal, honest placeholder.
//
// Shows the business's cashback rate, and an honestly-empty "recent visits"
// state. Searched the whole codebase for any existing in-store cashback
// visit tracking (collections, fields) to reuse — none exists yet. This
// screen deliberately does NOT invent mock visit data to fill the gap; per
// the task's own rule, flag it instead. When visit tracking is built, wire
// its query in below where marked.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'partner_account_screen.dart';

class InStoreModeScreen extends StatelessWidget {
  const InStoreModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final business = auth.businessData ?? const <String, dynamic>{};
    final instore =
        (business['instore'] as Map?)?.cast<String, dynamic>() ?? const {};
    // Fall back through the legacy top-level fields the `partners` ->
    // `businesses` migration copies as-is (partnerRate / cashbackPercent)
    // for businesses that haven't had `instore.cashbackRate` set directly.
    final rate = instore['cashbackRate'] ??
        business['cashbackPercent'] ??
        business['partnerRate'];

    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      appBar: AppBar(
        backgroundColor: GoOutsDarkColors.railDark,
        title: const Text('In-Store'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Account',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PartnerAccountScreen()),
            ),
          ),
        ],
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
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: GoOutsDarkColors.brand.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.percent,
                      color: GoOutsDarkColors.brand, size: 28),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cashback rate',
                        style: TextStyle(color: Colors.white60, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(
                      rate != null ? '$rate%' : 'Not set yet',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('Recent visits',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 40),
            decoration: BoxDecoration(
              color: GoOutsDarkColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              children: [
                Icon(Icons.storefront_outlined, color: Colors.white24, size: 36),
                SizedBox(height: 10),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Visit tracking is not built yet. This will show '
                    'in-store cashback visits here once it is.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
