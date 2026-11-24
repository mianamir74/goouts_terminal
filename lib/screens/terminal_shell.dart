import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';
import 'live_orders_screen.dart';
import 'item_availability_screen.dart';
import 'order_history_screen.dart';
import 'printer_settings_screen.dart';

// Four destinations only.
//
// The original merchant_terminal shell had six: Home, Orders, 86d Items,
// History, Menu, Settings. Home became the GoOuts Business dashboard and Menu
// became menu management there, because both are owner work rather than
// service work.
class TerminalShell extends StatefulWidget {
  const TerminalShell({super.key});
  @override
  State<TerminalShell> createState() => _TerminalShellState();
}

class _TerminalShellState extends State<TerminalShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthService>();
      context.read<OrderService>().init(auth.merchantId);
      context.read<MenuService>().init(auth.merchantId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final orders = context.watch<OrderService>();
    final online = (auth.merchantData?['isOnline'] ?? true) as bool;

    const screens = [
      LiveOrdersScreen(),
      ItemAvailabilityScreen(),
      OrderHistoryScreen(),
      PrinterSettingsScreen(),
    ];

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 88,
            color: GoOutsDarkColors.railDark,
            child: Column(
              children: [
                const SizedBox(height: 20),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: GoOutsDarkColors.brand,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.restaurant,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(height: 24),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 12),
                _nav(0, Icons.receipt_long_outlined, Icons.receipt_long,
                    'Orders', orders.pendingCount),
                _nav(1, Icons.toggle_on_outlined, Icons.toggle_on,
                    '86d Items', 0),
                _nav(2, Icons.history_outlined, Icons.history, 'History', 0),
                _nav(3, Icons.settings_outlined, Icons.settings, 'Settings', 0),
                const Spacer(),
                _onlineIndicator(auth, online),
                const SizedBox(height: 20),
              ],
            ),
          ),
          Expanded(child: screens[_index]),
        ],
      ),
    );
  }

  Widget _nav(int index, IconData icon, IconData activeIcon, String label,
      int badge) {
    final selected = _index == index;
    final item = Tooltip(
      message: label,
      preferBelow: false,
      child: GestureDetector(
        onTap: () => setState(() => _index = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 64,
          height: 64,
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? GoOutsDarkColors.brand.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(
                    color: GoOutsDarkColors.brand.withValues(alpha: 0.4))
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? activeIcon : icon,
                  color: selected
                      ? GoOutsDarkColors.brand
                      : Colors.white38,
                  size: 26),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 9,
                      color: selected
                          ? GoOutsDarkColors.brand
                          : Colors.white38),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
    if (badge <= 0) return item;
    return Stack(children: [
      item,
      Positioned(
        right: 4,
        top: 4,
        child: Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
              color: GoOutsDarkColors.warning, shape: BoxShape.circle),
          child: Center(
            child: Text('$badge',
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.black)),
          ),
        ),
      ),
    ]);
  }

  Widget _onlineIndicator(AuthService auth, bool online) {
    final colour =
        online ? GoOutsDarkColors.success : GoOutsDarkColors.danger;
    return GestureDetector(
      onTap: () => auth.setOnlineStatus(!online),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.15),
          shape: BoxShape.circle,
          border: Border.all(color: colour),
        ),
        child: Icon(online ? Icons.wifi : Icons.wifi_off,
            color: colour, size: 22),
      ),
    );
  }
}
