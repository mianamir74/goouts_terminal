import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';

// ─────────────────────────────────────────────────────────────────────────────
// GoOuts Terminal — now GoOuts Partner
//
// REWORKED 11 September 2026 per design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §2
// and §7 step 5. Same phone-based sign-in as the consumer app (no separate
// email/password), landing on AuthGate, which decides between the login
// flow, a business picker, a "no verified business" message, or the
// PartnerShell — the mode-switching shell for Food / Stay / In-store.
//
// WHAT IS DELIBERATELY STILL NOT IN THIS APP
//   * Menu structure and pricing editing, earnings, payouts, documents,
//     campaigns — owner-admin work out of scope for this pass
//   * Any payout/bank-detail logic, anywhere, ever — see design doc §5
//   * Full Stay-mode host tooling (calendar, guest messaging, claims) —
//     Stay mode here is a deliberately minimal, honest "Bookings" list
//
// Landscape and immersive mode are set below because this is a fixed tablet
// for Food mode. Stay/In-store modes reuse the same shell rather than
// forcing a second app, per design/BUSINESS_ROLE_ARCHITECTURE.md §3.
// ─────────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Created directly (not via ChangeNotifierProvider's `create:`) so they can
  // be wired together below: AuthService.signOut() needs to reach these same
  // instances to reset their Firestore listeners on a shared-tablet sign-out
  // — see AuthService.attachFoodServices() / signOut().
  final orderService = OrderService();
  final menuService = MenuService();
  final authService = AuthService();
  authService.attachFoodServices(orderService, menuService);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authService),
        ChangeNotifierProvider.value(value: orderService),
        ChangeNotifierProvider.value(value: menuService),
      ],
      child: const GoOutsTerminalApp(),
    ),
  );
}

class GoOutsTerminalApp extends StatelessWidget {
  const GoOutsTerminalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoOuts Partner',
      debugShowCheckedModeBanner: false,
      theme: gooutsDarkTheme(),
      home: const AuthGate(),
    );
  }
}
