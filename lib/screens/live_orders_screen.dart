import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:async';
import 'package:goouts_partner_core/goouts_partner_core.dart';

class LiveOrdersScreen extends StatefulWidget {
  const LiveOrdersScreen({super.key});

  @override
  State<LiveOrdersScreen> createState() => _LiveOrdersScreenState();
}

class _LiveOrdersScreenState extends State<LiveOrdersScreen> {
  String? _selectedOrderId;
  Timer? _countdownTimer;
  Map<String, int> _countdowns = {};
  bool _substitutionSending = false;

  @override
  void initState() {
    super.initState();
    _startCountdownTimer();
  }

  void _startCountdownTimer() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        final keysToRemove = <String>[];
        _countdowns.forEach((id, secs) {
          if (secs <= 0) {
            keysToRemove.add(id);
            context.read<OrderService>().rejectOrder(id, 'Auto-rejected: No response within 60 seconds');
          } else {
            _countdowns[id] = secs - 1;
          }
        });
        keysToRemove.forEach(_countdowns.remove);
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _initCountdownForOrder(FoodOrder order) {
    if (order.status == OrderStatus.pending && !_countdowns.containsKey(order.id)) {
      _countdowns[order.id] = 60;
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderService = context.watch<OrderService>();
    final orders = orderService.activeOrders;

    for (final o in orders) { _initCountdownForOrder(o); }

    final selected = orders.isEmpty ? null
        : orders.firstWhere((o) => o.id == _selectedOrderId, orElse: () => orders.first);

    if (_selectedOrderId == null && orders.isNotEmpty) {
      _selectedOrderId = orders.first.id;
    }

    return Row(
      children: [
        // Order list panel
        Container(
          width: 380,
          decoration: const BoxDecoration(
            color: Color(0xFF081425),
            border: Border(right: BorderSide(color: Colors.white10)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Live Orders', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
                      ),
                      child: Text('${orders.length} active',
                          style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white10, height: 1),
              Expanded(
                child: orders.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 64, color: Colors.white12),
                            SizedBox(height: 16),
                            Text('No active orders', style: TextStyle(color: Colors.white38)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: orders.length,
                        itemBuilder: (context, i) => _orderListItem(orders[i]),
                      ),
              ),
            ],
          ),
        ),

        // Order detail panel
        Expanded(
          child: selected == null
              ? const Center(child: Text('Select an order to view details', style: TextStyle(color: Colors.white38)))
              : _orderDetail(selected),
        ),
      ],
    );
  }

  Widget _orderListItem(FoodOrder order) {
    final isSelected = order.id == _selectedOrderId;
    final countdown  = _countdowns[order.id];
    final hasPendingSub = order.substitutionRequest?['status'] == 'pending';

    return InkWell(
      onTap: () => setState(() => _selectedOrderId = order.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1E293B) : Colors.transparent,
          border: Border(
            bottom: const BorderSide(color: Colors.white10),
            left: BorderSide(
              color: isSelected ? const Color(0xFF0392CA) : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('#GO-${order.id.substring(0, 6).toUpperCase()}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                _statusChip(order.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(order.customerName, style: const TextStyle(fontSize: 15)),
            Text(order.itemsSummary, style: const TextStyle(color: Colors.white54, fontSize: 13)),
            if (hasPendingSub) ...[
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.swap_horiz_rounded, size: 13, color: Color(0xFFF59E0B)),
                const SizedBox(width: 4),
                const Text('Awaiting customer substitution response',
                    style: TextStyle(color: Color(0xFFF59E0B), fontSize: 11, fontWeight: FontWeight.bold)),
              ]),
            ],
            if (countdown != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.timer_outlined, size: 14, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 4),
                  Text('Auto-reject in ${countdown}s',
                      style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _orderDetail(FoodOrder order) {
    final countdown        = _countdowns[order.id];
    final sub              = order.substitutionRequest;
    final hasPendingSub    = sub?['status'] == 'pending';
    final subAllowed       = (order.status == OrderStatus.accepted || order.status == OrderStatus.preparing)
                             && !hasPendingSub;

    return Container(
      color: const Color(0xFF0D1B3E),
      padding: const EdgeInsets.all(36),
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
                  Text('Order #GO-${order.id.substring(0, 6).toUpperCase()}',
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  Text('${order.customerName}  •  ${_timeAgo(order.createdAt)}',
                      style: const TextStyle(fontSize: 16, color: Colors.white54)),
                ],
              ),
              _statusChip(order.status, large: true),
            ],
          ),
          const SizedBox(height: 8),
          if (order.deliveryAddress.isNotEmpty)
            Row(children: [
              const Icon(Icons.location_on_outlined, size: 16, color: Colors.white38),
              const SizedBox(width: 6),
              Text(order.deliveryAddress, style: const TextStyle(color: Colors.white54, fontSize: 14)),
            ]),
          if (order.freeDeliveryApplied)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.4)),
              ),
              child: const Text('Social Boost: Free delivery applied',
                  style: TextStyle(color: Color(0xFF7C3AED), fontSize: 12, fontWeight: FontWeight.bold)),
            ),

          // ── Substitution pending banner ──────────────────────────────────
          if (hasPendingSub) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
              ),
              child: Row(children: [
                const Icon(Icons.swap_horiz_rounded, color: Color(0xFFF59E0B), size: 22),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Awaiting customer response for: ${sub!['itemName'] ?? ''}',
                      style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 14)),
                  const Text('Customer is choosing a substitute or cancelling.',
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                ])),
              ]),
            ),
          ],

          const Divider(height: 40, color: Colors.white10),

          // Items
          Expanded(
            child: ListView(
              children: [
                ...order.items.asMap().entries.map((e) =>
                    _orderItemRow(order, e.key, e.value, subAllowed)),
                const Divider(color: Colors.white10, height: 32),
                _totalRow('Subtotal', '£${order.subtotal.toStringAsFixed(2)}'),
                _totalRow('Delivery Fee', order.freeDeliveryApplied ? 'FREE' : '£${order.deliveryFee.toStringAsFixed(2)}',
                    highlight: order.freeDeliveryApplied),
                const SizedBox(height: 8),
                _totalRow('TOTAL', '£${order.total.toStringAsFixed(2)}', isTotal: true),
                if (order.specialInstructions != null && order.specialInstructions!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, color: Color(0xFFF59E0B), size: 18),
                        const SizedBox(width: 10),
                        Expanded(child: Text(order.specialInstructions!,
                            style: const TextStyle(color: Colors.white70, fontSize: 14))),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Action footer
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(16),
            ),
            child: _buildActionButtons(order, countdown),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(FoodOrder order, int? countdown) {
    switch (order.status) {
      case OrderStatus.pending:
        return Column(
          children: [
            if (countdown != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: LinearProgressIndicator(
                  value: countdown / 60,
                  backgroundColor: Colors.white10,
                  color: countdown > 20 ? const Color(0xFF10B981) : Colors.red,
                ),
              ),
            Row(
              children: [
                Expanded(child: _actionBtn('REJECT', Colors.red, Icons.close, () => _showRejectDialog(order))),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: _actionBtn(
                    countdown != null ? 'ACCEPT  (${countdown}s)' : 'ACCEPT',
                    const Color(0xFF10B981),
                    Icons.check,
                    () => _showPrepTimeDialog(order),
                  ),
                ),
              ],
            ),
          ],
        );
      case OrderStatus.accepted:
        return _actionBtn('MARK AS PREPARING', const Color(0xFFF59E0B), Icons.kitchen,
            () => context.read<OrderService>().markAsPreparing(order.id));
      case OrderStatus.preparing:
        return _actionBtn('MARK AS READY FOR PICKUP', const Color(0xFF10B981), Icons.done_all,
            () => context.read<OrderService>().markAsReady(order.id));
      case OrderStatus.ready:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.delivery_dining, color: Color(0xFF10B981)),
                  SizedBox(width: 10),
                  Text('Waiting for driver pickup', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text('Show this QR to the driver',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrImageView(
                  data: order.id,
                  version: QrVersions.auto,
                  size: 180,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '#GO-${order.id.substring(0, 6).toUpperCase()}',
              style: const TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _actionBtn(String label, Color color, IconData icon, VoidCallback onTap) {
    return SizedBox(
      height: 72,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 24),
        label: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _showPrepTimeDialog(FoodOrder order) {
    int selectedMinutes = 15;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Set Preparation Time', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('How long will this order take to prepare?', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [10, 15, 20, 25, 30, 45, 60].map((mins) {
                  final isSelected = mins == selectedMinutes;
                  return GestureDetector(
                    onTap: () => setDialogState(() => selectedMinutes = mins),
                    child: Container(
                      width: 80,
                      height: 56,
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF0392CA) : const Color(0xFF0D1B3E),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isSelected ? const Color(0xFF0392CA) : Colors.white12),
                      ),
                      child: Center(
                        child: Text('$mins min', style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white54,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              onPressed: () {
                Navigator.pop(ctx);
                _countdowns.remove(order.id);
                context.read<OrderService>().acceptOrder(order.id, selectedMinutes);
              },
              child: Text('Accept — $selectedMinutes mins'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRejectDialog(FoodOrder order) {
    String reason = 'Item not available';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Reject Order', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Select a reason for rejecting this order:', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            // One RadioGroup wraps the tiles. Per-Radio groupValue and
            // onChanged were deprecated after Flutter 3.32.
            //
            // NOTE activeColor stays as it is here. It is NOT renamed to
            // activeThumbColor: that rename applies to Switch only. Doing it
            // blindly to a Radio broke the admin web build in July 2026.
            RadioGroup<String>(
              groupValue: reason,
              onChanged: (v) => setState(() => reason = v ?? reason),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in const [
                    'Item not available',
                    'Restaurant too busy',
                    'Delivery area not covered',
                    'Order value too low',
                    'Technical issue',
                  ])
                    RadioListTile<String>(
                      value: r,
                      title: Text(r),
                      activeColor: Colors.red,
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(ctx);
              _countdowns.remove(order.id);
              context.read<OrderService>().rejectOrder(order.id, reason);
            },
            child: const Text('Confirm Reject'),
          ),
        ],
      ),
    );
  }

  // ── Per-item row with optional "Mark Unavailable" button ─────────────────
  Widget _orderItemRow(FoodOrder order, int index, OrderItem item, bool subAllowed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: const Color(0xFF0392CA).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
            child: Center(child: Text('${item.quantity}x',
                style: const TextStyle(color: Color(0xFF0392CA), fontWeight: FontWeight.bold, fontSize: 13))),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ...item.modifiers.map((m) => Text('• $m', style: const TextStyle(color: Colors.white54, fontSize: 14))),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('£${(item.price * item.quantity).toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if (subAllowed) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _showSubstitutionDialog(order, index, item),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
                    ),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.warning_amber_rounded, size: 12, color: Colors.orange),
                      SizedBox(width: 4),
                      Text('Unavailable', style: TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ── Substitution dialog ───────────────────────────────────────────────────
  void _showSubstitutionDialog(FoodOrder order, int itemIndex, OrderItem item) {
    String reason = 'out_of_stock';
    final List<Map<String, dynamic>> alternatives = [];
    final altNameControllers = <TextEditingController>[];
    final altPriceControllers = <TextEditingController>[];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Row(children: [
            const Icon(Icons.swap_horiz_rounded, color: Color(0xFFF59E0B)),
            const SizedBox(width: 10),
            Expanded(child: Text('Item Unavailable: ${item.name}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          ]),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Reason:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    _reasonChip('out_of_stock',   'Out of Stock', reason, (v) => setS(() => reason = v)),
                    _reasonChip('quality_issue',  'Quality Issue', reason, (v) => setS(() => reason = v)),
                    _reasonChip('other',          'Other',        reason, (v) => setS(() => reason = v)),
                  ]),
                  const SizedBox(height: 20),
                  const Text('Suggest alternatives (optional — up to 3):',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 4),
                  const Text('Leave empty to remove the item and refund the customer.',
                      style: TextStyle(color: Colors.white38, fontSize: 11)),
                  const SizedBox(height: 12),
                  ...List.generate(alternatives.length, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: altNameControllers[i],
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Item name',
                              labelStyle: const TextStyle(color: Colors.white54),
                              filled: true, fillColor: const Color(0xFF0D1B3E),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none),
                            ),
                            onChanged: (v) => alternatives[i]['itemName'] = v,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: altPriceControllers[i],
                            style: const TextStyle(color: Colors.white),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: '£ Price',
                              labelStyle: const TextStyle(color: Colors.white54),
                              filled: true, fillColor: const Color(0xFF0D1B3E),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none),
                            ),
                            onChanged: (v) => alternatives[i]['price'] = double.tryParse(v) ?? 0.0,
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white38, size: 18),
                          onPressed: () => setS(() {
                            alternatives.removeAt(i);
                            altNameControllers[i].dispose();
                            altNameControllers.removeAt(i);
                            altPriceControllers[i].dispose();
                            altPriceControllers.removeAt(i);
                          }),
                        ),
                      ]),
                    );
                  }),
                  if (alternatives.length < 3)
                    TextButton.icon(
                      onPressed: () => setS(() {
                        alternatives.add({'itemId': 'alt_${alternatives.length}', 'itemName': '', 'price': 0.0});
                        altNameControllers.add(TextEditingController());
                        altPriceControllers.add(TextEditingController());
                      }),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Alternative'),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFF0392CA)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                for (final c in [...altNameControllers, ...altPriceControllers]) c.dispose();
                Navigator.pop(ctx);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
              onPressed: _substitutionSending ? null : () async {
                for (final c in [...altNameControllers, ...altPriceControllers]) c.dispose();
                Navigator.pop(ctx);
                setState(() => _substitutionSending = true);
                try {
                  final fn = FirebaseFunctions.instanceFor(region: 'europe-west1');
                  await fn.httpsCallable('requestItemSubstitution').call({
                    'orderId'      : order.id,
                    'itemLineIndex': itemIndex,
                    'itemId'       : item.itemId,
                    'itemName'     : item.name,
                    'originalPrice': item.price,
                    'originalQty'  : item.quantity,
                    'reason'       : reason,
                    'alternatives' : alternatives
                        .where((a) => (a['itemName'] as String).trim().isNotEmpty)
                        .toList(),
                  });
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Customer notified — awaiting their response.'),
                          backgroundColor: Color(0xFFF59E0B)),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _substitutionSending = false);
                }
              },
              child: const Text('Notify Customer'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reasonChip(String value, String label, String selected, ValueChanged<String> onSelect) {
    final isSelected = value == selected;
    return GestureDetector(
      onTap: () => onSelect(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF59E0B).withValues(alpha: 0.2) : const Color(0xFF0D1B3E),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? const Color(0xFFF59E0B) : Colors.white12),
        ),
        child: Text(label, style: TextStyle(
            color: isSelected ? const Color(0xFFF59E0B) : Colors.white54,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12)),
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool isTotal = false, bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(
              fontSize: isTotal ? 22 : 15,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              color: isTotal ? Colors.white : Colors.white60)),
          Text(value, style: TextStyle(
              fontSize: isTotal ? 26 : 15,
              fontWeight: FontWeight.bold,
              color: highlight ? const Color(0xFF7C3AED) : (isTotal ? const Color(0xFF10B981) : Colors.white))),
        ],
      ),
    );
  }

  Widget _statusChip(OrderStatus status, {bool large = false}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 16 : 10, vertical: large ? 6 : 3),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: status.color.withValues(alpha: 0.5)),
      ),
      child: Text(status.label,
          style: TextStyle(color: status.color, fontWeight: FontWeight.bold, fontSize: large ? 14 : 11)),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    return '${diff.inHours}h ago';
  }
}
