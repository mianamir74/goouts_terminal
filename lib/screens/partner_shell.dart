// GOOUTS PARTNER SHELL — the top-level shell after login+business
// resolution, per design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §2 and
// design/BUSINESS_ROLE_ARCHITECTURE.md §3.
//
// Reads the resolved business's `lines` array. One line -> no switcher at
// all, that mode's own screens fill the whole tablet exactly as before
// ("a business with one line must not pay a complexity tax for lines it
// does not have"). More than one line -> a slim header with a segmented
// mode switcher.
//
// Food mode is TerminalShell, completely unchanged — same
// live_orders_screen.dart / item_availability_screen.dart /
// order_history_screen.dart / printer_settings_screen.dart as before, just
// now reachable.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'terminal_shell.dart';
import 'stay_mode_screen.dart';
import 'stay_pin_gate_screen.dart';
import 'instore_mode_screen.dart';
import 'partner_account_screen.dart';

enum PartnerMode { food, stay, instore }

class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  PartnerMode _mode = PartnerMode.food;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final lines = auth.lines;

    final availableModes = <PartnerMode>[
      if (lines.contains('food')) PartnerMode.food,
      if (lines.contains('stay')) PartnerMode.stay,
      if (lines.contains('instore')) PartnerMode.instore,
    ];
    // Defensive: never strand the tablet on a blank screen if `lines` is
    // empty or contains something unrecognised.
    if (availableModes.isEmpty) availableModes.add(PartnerMode.food);
    if (!availableModes.contains(_mode)) _mode = availableModes.first;

    // ⚠ Stay-mode PIN gate — GoOuts Partner review Fix 5. Stay mode shows
    // real guest booking data on a tablet that sits in a shared kitchen, so
    // it is never shown directly: required the first time it's opened in a
    // session, and again once AuthService.stayUnlockValid goes stale (10
    // minutes since the last unlock, tracked in-memory only — see that
    // getter's doc comment). auth.stayUnlockValid is re-evaluated on every
    // build, so simply switching mode chips re-checks it.
    Widget stayContent() {
      if (!auth.stayUnlockValid) {
        return StayPinGateScreen(onUnlocked: () => setState(() {}));
      }
      return const StayModeScreen();
    }

    final Widget content = switch (_mode) {
      PartnerMode.food => const TerminalShell(),
      PartnerMode.stay => stayContent(),
      PartnerMode.instore => const InStoreModeScreen(),
    };

    if (availableModes.length <= 1) {
      // No switcher, no complexity tax — this mode's own screens, full
      // tablet, exactly as if this were still a single-purpose app.
      return content;
    }

    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      body: Column(
        children: [
          _ModeHeader(
            businessName: auth.businessName,
            modes: availableModes,
            current: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }
}

class _ModeHeader extends StatelessWidget {
  final String businessName;
  final List<PartnerMode> modes;
  final PartnerMode current;
  final ValueChanged<PartnerMode> onChanged;

  const _ModeHeader({
    required this.businessName,
    required this.modes,
    required this.current,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      color: GoOutsDarkColors.railDark,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Icon(Icons.storefront, color: GoOutsDarkColors.brand, size: 20),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              businessName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children:
                      modes.map((m) => _ModeChip(
                            mode: m,
                            selected: m == current,
                            onTap: () => onChanged(m),
                          )).toList(),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline, color: Colors.white70),
            tooltip: 'Account',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PartnerAccountScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final PartnerMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip(
      {required this.mode, required this.selected, required this.onTap});

  String get _label => switch (mode) {
        PartnerMode.food => 'Food',
        PartnerMode.stay => 'Stay',
        PartnerMode.instore => 'In-Store',
      };

  IconData get _icon => switch (mode) {
        PartnerMode.food => Icons.restaurant,
        PartnerMode.stay => Icons.night_shelter_outlined,
        PartnerMode.instore => Icons.storefront_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? GoOutsDarkColors.brand.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? GoOutsDarkColors.brand.withValues(alpha: 0.5)
                  : Colors.white12,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_icon,
                  size: 16,
                  color: selected ? GoOutsDarkColors.brand : Colors.white54),
              const SizedBox(width: 6),
              Text(_label,
                  style: TextStyle(
                      fontSize: 13,
                      color: selected ? GoOutsDarkColors.brand : Colors.white54,
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
            ],
          ),
        ),
      ),
    );
  }
}
