import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

/// Shown when one phone number owns more than one verified business — the
/// task's explicit "let them pick which business to operate as" case.
class BusinessPickerScreen extends StatelessWidget {
  const BusinessPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final candidates = auth.candidateBusinesses;

    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choose a business',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'This phone number is linked to ${candidates.length} '
                    'verified GoOuts Partner businesses. Pick which one to '
                    'operate.',
                    style: const TextStyle(color: Colors.white60, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  ...candidates.map((b) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: GoOutsDarkColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => context
                                .read<AuthService>()
                                .selectBusiness(b['id'] as String, b),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: GoOutsDarkColors.brand
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(Icons.storefront,
                                        color: GoOutsDarkColors.brand),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _displayName(b),
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          (List<String>.from(
                                                  b['lines'] ?? const []))
                                              .join(' · '),
                                          style: const TextStyle(
                                              color: Colors.white38,
                                              fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right,
                                      color: Colors.white38),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.read<AuthService>().signOut(),
                    child: const Text('Sign out',
                        style: TextStyle(color: Colors.white38)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _displayName(Map<String, dynamic> b) {
    final trading = b['tradingName'] as String?;
    if (trading != null && trading.isNotEmpty) return trading;
    final legal = b['legalName'] as String?;
    if (legal != null && legal.isNotEmpty) return legal;
    return 'Business';
  }
}
