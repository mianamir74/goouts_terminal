import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  DateTime _selectedDate = DateTime.now();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    final auth = context.read<AuthService>();
    await context.read<OrderService>().fetchHistory(
          merchantId: auth.merchantId ?? '',
          date: _selectedDate,
        );
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(primary: Color(0xFF0392CA)),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _loadHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrderService>();
    final history = orders.historyOrders;
    final fmt = NumberFormat.currency(locale: 'en_GB', symbol: '£');
    final dateFmt = DateFormat('d MMM yyyy');
    final timeFmt = DateFormat('HH:mm');

    final totalSales = history
        .where((o) => o.status == OrderStatus.delivered)
        .fold<double>(0, (s, o) => s + o.total);
    final cancelled = history.where((o) => o.status == OrderStatus.cancelled).length;
    final delivered = history.where((o) => o.status == OrderStatus.delivered).length;

    // Top item
    final itemCounts = <String, int>{};
    for (final order in history.where((o) => o.status == OrderStatus.delivered)) {
      for (final item in order.items) {
        itemCounts[item.name] = (itemCounts[item.name] ?? 0) + item.quantity;
      }
    }
    String? topItem;
    int topCount = 0;
    itemCounts.forEach((name, count) {
      if (count > topCount) { topItem = name; topCount = count; }
    });

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B3E),
      body: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Order History', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                    Text('Showing orders for ${dateFmt.format(_selectedDate)}',
                        style: const TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E293B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(dateFmt.format(_selectedDate)),
                  onPressed: _pickDate,
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Summary cards
            Row(
              children: [
                _summaryCard('Orders Completed', '$delivered', const Color(0xFF10B981), Icons.check_circle_outline),
                const SizedBox(width: 16),
                _summaryCard('Total Sales', fmt.format(totalSales), const Color(0xFF0392CA), Icons.payments_outlined),
                const SizedBox(width: 16),
                _summaryCard('Cancelled', '$cancelled', Colors.red, Icons.cancel_outlined),
                const SizedBox(width: 16),
                _summaryCard('Top Item', topItem ?? 'None', const Color(0xFFF59E0B), Icons.star_outline),
              ],
            ),
            const SizedBox(height: 24),
            // Table header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 130, child: Text('Order ID', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                  SizedBox(width: 10),
                  Expanded(child: Text('Customer', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                  SizedBox(width: 90, child: Text('Items', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                  SizedBox(width: 110, child: Text('Total', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                  SizedBox(width: 80, child: Text('Time', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                  SizedBox(width: 120, child: Text('Status', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                  SizedBox(width: 80, child: Text('Receipt', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold))),
                ],
              ),
            ),
            const SizedBox(height: 4),
            // Order rows
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF0392CA)))
                  : history.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.history, color: Colors.white12, size: 64),
                              const SizedBox(height: 16),
                              Text('No orders on ${dateFmt.format(_selectedDate)}.',
                                  style: const TextStyle(color: Colors.white38)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: history.length,
                          itemBuilder: (context, i) {
                            final order = history[i];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              decoration: BoxDecoration(
                                color: i.isEven ? const Color(0xFF1E293B).withValues(alpha: 0.7) : const Color(0xFF1E293B).withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 130,
                                    child: Text('#${order.id.substring(0, 8).toUpperCase()}',
                                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: Color(0xFF0392CA))),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(order.customerName, style: const TextStyle(fontWeight: FontWeight.w500))),
                                  SizedBox(
                                    width: 90,
                                    child: Text('${order.items.length} item${order.items.length != 1 ? 's' : ''}',
                                        style: const TextStyle(color: Colors.white70)),
                                  ),
                                  SizedBox(
                                    width: 110,
                                    child: Text(fmt.format(order.total),
                                        style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  SizedBox(
                                    width: 80,
                                    child: Text(timeFmt.format(order.createdAt), style: const TextStyle(color: Colors.white54)),
                                  ),
                                  SizedBox(
                                    width: 120,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: order.status.color.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(order.status.label,
                                          style: TextStyle(color: order.status.color, fontSize: 11, fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 80,
                                    child: TextButton.icon(
                                      icon: const Icon(Icons.print_outlined, size: 16),
                                      label: const Text('REPRINT', style: TextStyle(fontSize: 10)),
                                      style: TextButton.styleFrom(foregroundColor: Colors.white38),
                                      onPressed: () => _reprintReceipt(order),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _reprintReceipt(FoodOrder order) {
    // Placeholder — printing wired via bluetooth_print in settings_screen
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Reprinting receipt for #${order.id.substring(0, 8).toUpperCase()}'),
        backgroundColor: const Color(0xFF1E293B),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
