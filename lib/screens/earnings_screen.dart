// EARNINGS — read-only view, per
// design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §5 ("Lead Partners must NOT see
// or claim a payout inside the app... Balance and referral list are shown
// read-only in-app; actual payout happens through a portal... a human at
// GoOuts still approves and moves the actual money manually").
//
// Covers BOTH audiences from one widget, per the doc's own framing ("one
// portal, two audiences (Partners see orders/bookings; Lead Partners see
// referrals and residual balance), not two separate builds") — here that
// "portal" is this same GoOuts Partner app, reusing its existing phone-OTP
// login rather than standing up a fourth separate app.
//
// ⚠ NEVER add a payout/withdraw button or a bank-details field here. GoOuts
// is a technology provider under the Payment Services Regulations 2017 — it
// does not hold or move funds itself. Payout stays a manual, admin-approved
// process outside this screen, contacted via support@goouts.co.uk (the real
// contact address already used elsewhere in this codebase — see
// goouts_app/lib/screens/faq_screen.dart).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

class EarningsScreen extends StatelessWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      appBar: AppBar(
        backgroundColor: GoOutsDarkColors.railDark,
        title: const Text('Earnings'),
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: EarningsBody(),
      ),
    );
  }
}

/// The actual content, factored out so LeadPartnerHomeScreen (the
/// earnings-only home for a signed-in phone number with no verified
/// business) can reuse it without a second Scaffold/AppBar nested inside
/// its own.
class EarningsBody extends StatelessWidget {
  const EarningsBody({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final business = auth.businessData;
    final leadPartner = auth.leadPartnerData;

    final sections = <Widget>[];

    if (business != null) {
      sections.add(_PartnerEarningsCard(business: business));
      sections.add(const SizedBox(height: 20));
    }

    if (leadPartner != null) {
      sections.add(_LeadPartnerEarningsCard(
        leadPartnerData: leadPartner,
        uid: auth.user?.uid ?? '',
      ));
      sections.add(const SizedBox(height: 20));
    }

    if (business == null && leadPartner == null) {
      // Defensive only — the screens that push/show this widget should
      // never reach it without one of the two, but never show a blank
      // page on a shared device if that assumption is ever wrong.
      sections.add(const _InfoCard(
        icon: Icons.info_outline,
        text: 'No earnings data found for this account yet.',
      ));
      sections.add(const SizedBox(height: 20));
    }

    sections.add(const _PayoutContactCard());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections,
    );
  }
}

// ── Partner (real business) earnings ───────────────────────────────────────

class _PartnerEarningsCard extends StatelessWidget {
  final Map<String, dynamic> business;
  const _PartnerEarningsCard({required this.business});

  @override
  Widget build(BuildContext context) {
    final partnerRate = business['partnerRate'];
    final gooutsCommission = business['gooutsCommission'];
    final cashbackPercent = business['cashbackPercent'];

    final rateRows = <Widget>[];
    if (partnerRate != null) {
      rateRows.add(_rateRow('Partner rate', partnerRate));
    }
    if (gooutsCommission != null) {
      rateRows.add(_rateRow('GoOuts commission', gooutsCommission));
    }
    if (cashbackPercent != null) {
      rateRows.add(_rateRow('Cashback', cashbackPercent));
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: GoOutsDarkColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_outlined,
                  color: GoOutsDarkColors.brand, size: 20),
              const SizedBox(width: 10),
              const Text('Partner earnings',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 16),
          if (rateRows.isEmpty)
            const Text(
              'Your commission/cashback rate has not been set by the '
              'GoOuts team yet.',
              style: TextStyle(color: Colors.white38, fontSize: 13, height: 1.4),
            )
          else
            ...rateRows,
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: GoOutsDarkColors.navy,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.hourglass_empty, color: Colors.white38, size: 16),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Earnings history — coming soon. Per-order revenue for '
                    'this business is not yet tracked in a way this app can '
                    'show accurately, so nothing is fabricated here.',
                    style: TextStyle(
                        color: Colors.white54, fontSize: 12, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateRow(String label, dynamic value) {
    final display = (value is num) ? '${value.toString()}%' : value.toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 14)),
          Text(display,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

// ── Lead Partner (driver-referral role) residual earnings ─────────────────

class _LeadPartnerEarningsCard extends StatelessWidget {
  final Map<String, dynamic> leadPartnerData;
  final String uid;
  const _LeadPartnerEarningsCard({required this.leadPartnerData, required this.uid});

  double _num(String key) => (leadPartnerData[key] as num?)?.toDouble() ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final residualTotal = _num('residualTotal');
    final pendingPayout = _num('pendingPayout');
    final driverResidualEarned = _num('driverResidualEarned');
    final merchantResidualEarned = _num('merchantResidualEarned');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: GoOutsDarkColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_outlined,
                  color: GoOutsDarkColors.brand, size: 20),
              const SizedBox(width: 10),
              const Text('Lead Partner residual income',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _statBlock('Total earned',
                    '£${residualTotal.toStringAsFixed(2)}', Colors.white),
              ),
              Expanded(
                child: _statBlock('Pending payout',
                    '£${pendingPayout.toStringAsFixed(2)}', GoOutsDarkColors.brand),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: GoOutsDarkColors.navy,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _statBlock('Driver referrals',
                      '£${driverResidualEarned.toStringAsFixed(2)}', Colors.white,
                      small: true),
                ),
                Expanded(
                  child: _statBlock('Merchant referrals',
                      '£${merchantResidualEarned.toStringAsFixed(2)}', Colors.white,
                      small: true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (uid.isNotEmpty) _ReferralCountRow(uid: uid),
        ],
      ),
    );
  }

  Widget _statBlock(String label, String value, Color valueColor,
      {bool small = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                color: valueColor,
                fontSize: small ? 15 : 20,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}

/// Referral count — "cheaply available" per the task, one subcollection
/// read on open, not a live listener (this is a view-only summary screen,
/// not a live dashboard). Mirrors goouts_drapp's business_home_screen.dart
/// totalReferralsCount, reading the same /lead_partners/{uid}/sent_invites
/// subcollection, already readable by its owner per firestore.rules.
class _ReferralCountRow extends StatelessWidget {
  final String uid;
  const _ReferralCountRow({required this.uid});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance
          .collection('lead_partners')
          .doc(uid)
          .collection('sent_invites')
          .get(),
      builder: (context, snapshot) {
        String display;
        if (snapshot.connectionState != ConnectionState.done) {
          display = '…';
        } else if (snapshot.hasError) {
          display = '—';
        } else {
          display = '${snapshot.data?.docs.length ?? 0}';
        }
        return Row(
          children: [
            const Icon(Icons.group_outlined, color: Colors.white38, size: 16),
            const SizedBox(width: 8),
            Text('Total referrals sent: $display',
                style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ],
        );
      },
    );
  }
}

// ── Shared bits ─────────────────────────────────────────────────────────

class _PayoutContactCard extends StatelessWidget {
  const _PayoutContactCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GoOutsDarkColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.mail_outline, color: Colors.white38, size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This is a balance view only — there is no payout button here. '
              'Payout is arranged directly with the GoOuts team: '
              'support@goouts.co.uk.',
              style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoCard({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GoOutsDarkColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white38, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
