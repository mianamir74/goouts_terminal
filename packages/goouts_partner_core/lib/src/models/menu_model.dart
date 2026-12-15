import 'package:cloud_firestore/cloud_firestore.dart';

class MenuModifier {
  final String id;
  final String name;
  final double extraCost;
  bool available;

  MenuModifier({
    required this.id,
    required this.name,
    required this.extraCost,
    this.available = true,
  });

  factory MenuModifier.fromMap(Map<String, dynamic> map) {
    return MenuModifier(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      extraCost: (map['extraCost'] ?? 0).toDouble(),
      available: map['available'] ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'extraCost': extraCost,
    'available': available,
  };
}

class MenuItem {
  final String id;
  final String categoryId;
  final String name;
  final String description;
  final double price;
  final String? imageUrl;
  bool available;
  final List<MenuModifier> modifiers;
  final int sortOrder;

  MenuItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.price,
    this.imageUrl,
    this.available = true,
    this.modifiers = const [],
    this.sortOrder = 0,
  });

  factory MenuItem.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MenuItem(
      id: doc.id,
      categoryId: data['categoryId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      price: (data['price'] ?? 0).toDouble(),
      imageUrl: data['imageUrl'],
      // ⚠ Real `merchants/{id}/menu_items` docs (written by MenuService, read
      // by food_menu_screen.dart's consumer query and by priceBasket in
      // food_orders.js) use `isAvailable` / `position`, not `available` /
      // `sortOrder`. This class's own field names stay as-is (internal
      // terminology, not read anywhere by field-string) — only the Firestore
      // keys read here are corrected.
      available: data['isAvailable'] ?? true,
      modifiers: (data['modifiers'] as List? ?? [])
          .map((m) => MenuModifier.fromMap(m))
          .toList(),
      sortOrder: data['position'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'categoryId': categoryId,
    'name': name,
    'description': description,
    'price': price,
    'imageUrl': imageUrl,
    'isAvailable': available,
    'modifiers': modifiers.map((m) => m.toMap()).toList(),
    'position': sortOrder,
  };
}

class MenuCategory {
  final String id;
  final String name;
  bool available;
  final int sortOrder;
  List<MenuItem> items;

  MenuCategory({
    required this.id,
    required this.name,
    this.available = true,
    this.sortOrder = 0,
    this.items = const [],
  });

  factory MenuCategory.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MenuCategory(
      id: doc.id,
      name: data['name'] ?? '',
      // ⚠ Real `merchants/{id}/menu_categories` docs use `isAvailable` /
      // `position` — see the matching note on MenuItem.fromDoc above.
      available: data['isAvailable'] ?? true,
      sortOrder: data['position'] ?? 0,
    );
  }
}
