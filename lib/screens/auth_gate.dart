import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'partner_login_screen.dart';
import 'business_picker_screen.dart';
import 'no_business_found_screen.dart';
import 'partner_shell.dart';
import 'lead_partner_home_screen.dart';

/// Single entry point that decides what the operator sees, driven entirely
/// by AuthService's ChangeNotifier state — no named routes, no manual
/// Navigator pushes for the top-level flow.
///
/// State machine:
///   loading            -> splash
///   not signed in       -> PartnerLoginScreen (phone + OTP)
///   signed in, lookup idle/loading -> splash, and kick off resolveBusiness()
///   signed in, no verified business, no Lead Partner doc -> NoBusinessFoundScreen
///   signed in, no verified business, but IS a Lead Partner -> LeadPartnerHomeScreen
///   signed in, multiple verified businesses -> BusinessPickerScreen
///   signed in, one resolved business -> PartnerShell
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    if (auth.isLoading) {
      return const _Splash();
    }

    if (!auth.isLoggedIn) {
      return const PartnerLoginScreen();
    }

    switch (auth.businessLookupStatus) {
      case BusinessLookupStatus.idle:
        // Signed in already (e.g. app relaunch with an existing Firebase
        // session) but no lookup has run yet this app-open. Kick it off
        // once, after this frame so we don't call setState during build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.read<AuthService>().resolveBusiness();
        });
        return const _Splash();
      case BusinessLookupStatus.loading:
        return const _Splash();
      case BusinessLookupStatus.none:
        return const NoBusinessFoundScreen();
      case BusinessLookupStatus.leadPartnerOnly:
        return const LeadPartnerHomeScreen();
      case BusinessLookupStatus.multiple:
        return const BusinessPickerScreen();
      case BusinessLookupStatus.resolved:
        return const PartnerShell();
    }
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      body: Center(
        child: CircularProgressIndicator(color: GoOutsDarkColors.brand),
      ),
    );
  }
}
