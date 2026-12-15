import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class OrderItem {
  final String itemId;
  final String name;
  final int quantity;
  final double price;
  final List<String> modifiers;

  OrderItem({
    required this.itemId,
    required this.name,
    required this.quantity,
    required this.price,
    this.modifiers = const [],
  });

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      itemId: map['itemId'] ?? '',
      name: map['name'] ?? '',
      quantity: map['quantity'] ?? 1,
      price: (map['price'] ?? 0).toDouble(),
      modifiers: List<String>.from(map['modifiers'] ?? []),
    );
  }
}

// ⚠ FIXED 11 September 2026. driverAssigned/collected were never the real
// status strings written once a driver actually takes an order — see
// food_dispatch.js's acceptFoodOrder (writes 'driver_heading_to_restaurant')
// and goouts_drapp's active_delivery_screen.dart (writes 'driver_picked_up'
// then 'delivered'). Matching those two invented names against the real
// data meant FoodOrder.fromDoc's `s.name == status` lookup below never
// matched once a driver was involved, and silently fell back to
// OrderStatus.pending — a kitchen tablet showing an order already on its way
// to the customer as brand new. Values here now name the REAL statuses this
// project's own Cloud Functions write, read from food_dispatch.js,
// food_orders.js and food_restaurant_order_status.js directly rather than
// guessed. See statusFromFirestore() below for the string mapping, since
// Dart enum `.name` (camelCase) can never equal these (snake_case) strings.
enum OrderStatus {
  pending,
  accepted,
  preparing,
  ready,
  driverHeadingToRestaurant,
  driverPickedUp,
  delivered,
  rejected,
  cancelled,
  cancelledWithFee,
  refunded,
  scheduled,
}

/// Maps a `food_orders/{id}`.status string (as actually written by
/// createFoodOrder, food_dispatch.js, food_restaurant_order_status.js and
/// active_delivery_screen.dart) to [OrderStatus]. An unrecognised or absent
/// string falls back to [OrderStatus.pending] — same "absent must default to
/// the safest visible state" reasoning FoodOrder.fromDoc already used.
OrderStatus statusFromFirestore(String? raw) {
  switch (raw) {
    case 'pending': return OrderStatus.pending;
    case 'accepted': return OrderStatus.accepted;
    case 'preparing': return OrderStatus.preparing;
    case 'ready': return OrderStatus.ready;
    case 'driver_heading_to_restaurant': return OrderStatus.driverHeadingToRestaurant;
    case 'driver_picked_up': return OrderStatus.driverPickedUp;
    case 'delivered': return OrderStatus.delivered;
    case 'rejected': return OrderStatus.rejected;
    case 'cancelled': return OrderStatus.cancelled;
    case 'cancelled_with_fee': return OrderStatus.cancelledWithFee;
    case 'refunded': return OrderStatus.refunded;
    case 'scheduled': return OrderStatus.scheduled;
    default: return OrderStatus.pending;
  }
}

extension OrderStatusExt on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.pending: return 'NEW';
      case OrderStatus.accepted: return 'ACCEPTED';
      case OrderStatus.preparing: return 'PREPARING';
      case OrderStatus.ready: return 'READY';
      case OrderStatus.driverHeadingToRestaurant: return 'DRIVER HEADING TO YOU';
      case OrderStatus.driverPickedUp: return 'PICKED UP';
      case OrderStatus.delivered: return 'DELIVERED';
      case OrderStatus.rejected: return 'REJECTED';
      case OrderStatus.cancelled: return 'CANCELLED';
      case OrderStatus.cancelledWithFee: return 'CANCELLED';
      case OrderStatus.refunded: return 'REFUNDED';
      case OrderStatus.scheduled: return 'SCHEDULED';
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.pending: return const Color(0xFF0392CA);
      case OrderStatus.accepted: return const Color(0xFF7C3AED);
      case OrderStatus.preparing: return const Color(0xFFF59E0B);
      case OrderStatus.ready: return const Color(0xFF10B981);
      case OrderStatus.driverHeadingToRestaurant: return const Color(0xFF10B981);
      case OrderStatus.driverPickedUp: return const Color(0xFF10B981);
      case OrderStatus.delivered: return const Color(0xFF10B981);
      case OrderStatus.rejected: return Colors.red;
      case OrderStatus.cancelled: return Colors.red;
      case OrderStatus.cancelledWithFee: return Colors.red;
      case OrderStatus.refunded: return const Color(0xFFF59E0B);
      case OrderStatus.scheduled: return const Color(0xFF0392CA);
    }
  }
}

class FoodOrder {
  final String id;
  final String merchantId;
  final String customerId;
  final String customerName;
  final String? driverId;
  final String? driverName;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double total;
  final OrderStatus status;
  final String deliveryAddress;
  final String? specialInstructions;
  final DateTime createdAt;
  final int? prepTimeMinutes;
  final bool socialBoostUsed;
  final bool freeDeliveryApplied;
  final Map<String, dynamic>? substitutionRequest;

  FoodOrder({
    required this.id,
    required this.merchantId,
    required this.customerId,
    required this.customerName,
    this.driverId,
    this.driverName,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.status,
    required this.deliveryAddress,
    this.specialInstructions,
    required this.createdAt,
    this.prepTimeMinutes,
    this.socialBoostUsed = false,
    this.freeDeliveryApplied = false,
    this.substitutionRequest,
  });

  factory FoodOrder.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FoodOrder(
      id: doc.id,
      // ⚠ The live `food_orders` documents (createFoodOrder, food_orders.js)
      // write the merchant/restaurant reference as `restaurantId`, never
      // `merchantId` — this class's own field is just named `merchantId` to
      // match this app's internal terminology (see AuthService.merchantId).
      merchantId: data['restaurantId'] ?? '',
      customerId: data['customerId'] ?? '',
      customerName: data['customerName'] ?? 'Customer',
      driverId: data['driverId'],
      driverName: data['driverName'],
      items: (data['items'] as List? ?? [])
          .map((i) => OrderItem.fromMap(i))
          .toList(),
      subtotal: (data['subtotal'] ?? 0).toDouble(),
      deliveryFee: (data['deliveryFee'] ?? 0).toDouble(),
      total: (data['total'] ?? 0).toDouble(),
      // ⚠ NOT `OrderStatus.values.firstWhere((s) => s.name == ...)` any more
      // — half the real statuses (driver_heading_to_restaurant,
      // driver_picked_up, cancelled_with_fee) are snake_case strings that no
      // Dart enum member's camelCase `.name` can ever equal. See
      // statusFromFirestore() above.
      status: statusFromFirestore(data['status'] as String?),
      deliveryAddress: data['deliveryAddress'] ?? '',
      // ⚠ createFoodOrder (food_orders.js) writes this note as `specialNote`,
      // not `specialInstructions` — reading the wrong key silently hid every
      // customer's order note.
      specialInstructions: data['specialNote'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      prepTimeMinutes: data['prepTimeMinutes'],
      socialBoostUsed: data['socialBoostUsed'] ?? false,
      freeDeliveryApplied: data['freeDeliveryApplied'] ?? false,
      substitutionRequest: data['substitutionRequest'] as Map<String, dynamic>?,
    );
  }

  String get itemsSummary =>
      '${items.length} item${items.length != 1 ? 's' : ''} • £${total.toStringAsFixed(2)}';
}
