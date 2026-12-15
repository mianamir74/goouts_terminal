import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:audioplayers/audioplayers.dart';
import '../models/order_model.dart';

class OrderService extends ChangeNotifier {
  final _db = FirebaseFirestore.instance;
  final _audio = AudioPlayer();
  // ⚠ CHANGED 11 September 2026 — GoOuts Partner review. accept/reject/
  // markAsPreparing/markAsReady used to write straight to
  // food_orders/{id}.update(...), which firestore.rules has always refused
  // (`allow update: if false` — "the callables above only"). There was no
  // callable for the restaurant side of that sentence, only the driver side
  // (acceptFoodOrder/declineFoodOrder). updateFoodOrderStatus
  // (admin_panel/functions/food_restaurant_order_status.js) is that missing
  // callable — it verifies server-side, via the Admin SDK, that this
  // signed-in partner's verified business actually owns this order's
  // restaurantId before writing anything. See that file for the full status
  // lifecycle and why declining does not (yet) trigger a refund.
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');

  List<FoodOrder> _activeOrders = [];
  List<FoodOrder> _historyOrders = [];
  bool _isLoading = false;
  String? _merchantId;

  // ⚠ This service is an app-lifetime singleton (one instance for the whole
  // tablet's process, provided once in main.dart). On a SHARED tablet a
  // different business can sign in without the process restarting, so the
  // Firestore listener below MUST be torn down on merchant switch / sign-out
  // — otherwise Partner A's stream keeps firing after Partner B signs in and
  // can overwrite B's live orders with A's. See init() and reset().
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersSub;

  List<FoodOrder> get activeOrders => _activeOrders;
  List<FoodOrder> get historyOrders => _historyOrders;
  bool get isLoading => _isLoading;
  int get pendingCount => _activeOrders.where((o) => o.status == OrderStatus.pending).length;

  // Active statuses shown on the live orders screen
  //
  // ⚠ FIXED 11 September 2026 — 'driverAssigned'/'collected' were never the
  // real strings written once a driver takes an order (acceptFoodOrder /
  // active_delivery_screen.dart write 'driver_heading_to_restaurant' /
  // 'driver_picked_up' — see food_dispatch.js). An order in one of those two
  // real statuses matched neither string here, so this whereIn query simply
  // never returned it: the kitchen terminal's live orders list silently
  // dropped an order the instant a driver picked it up, long before it was
  // actually delivered. See order_model.dart's OrderStatus for the same fix
  // on the read/display side.
  static const _activeStatuses = [
    'pending', 'accepted', 'preparing', 'ready',
    'driver_heading_to_restaurant', 'driver_picked_up',
  ];

  void init(String merchantId) {
    if (_merchantId == merchantId) return;
    // Switching merchant — a fresh sign-in, a business_picker_screen.dart
    // selection, or (via reset() first, see below) a different partner
    // signing in on this shared tablet. The previous listener must be
    // cancelled before a new one is attached, or it keeps delivering events
    // in the background and can stomp this merchant's orders with the old
    // one's data.
    _ordersSub?.cancel();
    _ordersSub = null;
    _merchantId = merchantId;
    _activeOrders = [];
    _historyOrders = [];
    _listenToActiveOrders();
  }

  void _listenToActiveOrders() {
    if (_merchantId == null) return;
    // Captured so the listener below can tell whether it is still current
    // when an event arrives — closes the race where an in-flight callback
    // from a listener that init()/reset() already cancelled still lands.
    final subscribedMerchantId = _merchantId;

    _ordersSub = _db
        .collection('food_orders')
        .where('restaurantId', isEqualTo: _merchantId)
        .where('status', whereIn: _activeStatuses)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snapshot) {
      if (_merchantId != subscribedMerchantId) return;

      final prev = List<FoodOrder>.from(_activeOrders);
      _activeOrders = snapshot.docs.map((d) => FoodOrder.fromDoc(d)).toList();

      // Play alert if a new pending order has arrived
      final newPending = _activeOrders.where((o) => o.status == OrderStatus.pending).toList();
      final prevPending = prev.where((o) => o.status == OrderStatus.pending).toList();
      if (newPending.length > prevPending.length) {
        _playAlert();
      }

      notifyListeners();
    });
  }

  /// Cancels the active Firestore listener and clears all cached order data.
  ///
  /// Called from AuthService.signOut() (wired in main.dart) so that when a
  /// different business signs in on this shared tablet, this service starts
  /// clean instead of a stale listener continuing to deliver the previous
  /// partner's orders into the new partner's session.
  void reset() {
    _ordersSub?.cancel();
    _ordersSub = null;
    _merchantId = null;
    _activeOrders = [];
    _historyOrders = [];
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _playAlert() async {
    try {
      await _audio.play(AssetSource('sounds/new_order.mp3'));
    } catch (_) {}
  }

  Future<void> acceptOrder(String orderId, int prepTimeMinutes) async {
    await _functions.httpsCallable('updateFoodOrderStatus').call({
      'orderId': orderId,
      'newStatus': 'accepted',
      'prepTimeMinutes': prepTimeMinutes,
    });
  }

  Future<void> rejectOrder(String orderId, String reason) async {
    // ⚠ WRITES 'rejected' SERVER SIDE NOW, NOT 'cancelled'. See
    // food_restaurant_order_status.js's header — index.js's cancelFoodOrder
    // already treats 'rejected' as the real, distinct status for "the
    // restaurant ended this order", separate from a customer-initiated
    // 'cancelled'/'cancelled_with_fee'. This method's own name and signature
    // are unchanged, so no call site needs to change.
    await _functions.httpsCallable('updateFoodOrderStatus').call({
      'orderId': orderId,
      'newStatus': 'rejected',
      'reason': reason,
    });
  }

  Future<void> markAsPreparing(String orderId) async {
    await _functions.httpsCallable('updateFoodOrderStatus').call({
      'orderId': orderId,
      'newStatus': 'preparing',
    });
  }

  Future<void> markAsReady(String orderId) async {
    await _functions.httpsCallable('updateFoodOrderStatus').call({
      'orderId': orderId,
      'newStatus': 'ready',
    });
  }

  Future<List<FoodOrder>> fetchHistory({
    required String merchantId,
    required DateTime date,
  }) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final snap = await _db
        .collection('food_orders')
        .where('restaurantId', isEqualTo: merchantId)
        // ⚠ 'rejected'/'cancelled_with_fee' ADDED 11 September 2026. rejectOrder
        // above now writes 'rejected' (not 'cancelled' — see that method), and
        // index.js's cancelFoodOrder can write 'cancelled_with_fee' on a late
        // customer cancellation. Both are real terminal statuses this history
        // query was missing entirely, which would have silently hidden those
        // orders from the terminal's own history screen.
        .where('status', whereIn: [
          'delivered', 'cancelled', 'cancelled_with_fee', 'rejected', 'refunded',
        ])
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('createdAt', isLessThan: Timestamp.fromDate(end))
        .orderBy('createdAt', descending: true)
        .get();

    _historyOrders = snap.docs.map((d) => FoodOrder.fromDoc(d)).toList();
    notifyListeners();
    return _historyOrders;
  }

  List<FoodOrder> get todayOrders => _historyOrders
      .where((o) => o.status == OrderStatus.delivered)
      .toList();

  double get todayRevenue => todayOrders
      .fold(0, (sum, o) => sum + o.total);

  double get averageOrderValue {
    final completed = _historyOrders.where((o) => o.status == OrderStatus.delivered).toList();
    if (completed.isEmpty) return 0;
    return todayRevenue / completed.length;
  }
}
