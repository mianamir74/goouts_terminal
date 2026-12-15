import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import '../models/menu_model.dart';

class MenuService extends ChangeNotifier {
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  List<MenuCategory> _categories = [];
  bool _isLoading = false;
  String? _merchantId;

  // ⚠ Same app-lifetime-singleton caveat as OrderService — see its header
  // comment. This listener must be cancelled on merchant switch / sign-out.
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _categoriesSub;

  List<MenuCategory> get categories => _categories;
  bool get isLoading => _isLoading;

  void init(String merchantId) {
    if (_merchantId == merchantId) return;
    // Switching merchant — cancel any previous listener before attaching a
    // new one. See OrderService.init() for why this matters on a shared
    // tablet.
    _categoriesSub?.cancel();
    _categoriesSub = null;
    _merchantId = merchantId;
    _categories = [];
    _listenToMenu();
  }

  void _listenToMenu() {
    if (_merchantId == null) return;
    // Captured so the listener can ignore events that arrive after init()/
    // reset() has already moved this service on to a different merchant (or
    // to none) — closes the same race described in OrderService.
    final subscribedMerchantId = _merchantId;

    // ⚠ COLLECTION NAMES AND SHAPE MUST MATCH THE REAL, LIVE MENU DATA.
    // Every other reader/writer of this data — the consumer app's food menu
    // screen (food_menu_screen.dart), the pricing engine that turns a basket
    // into a real order (priceBasket in food_orders.js), and the admin VAT
    // moderation tools (adminGetMenuItems etc. in index.js) — all use
    // `merchants/{id}/menu_categories` (snake_case) as the category
    // collection, and a FLAT SIBLING collection `merchants/{id}/menu_items`
    // (also snake_case) for items, linked to their category via a
    // `categoryId` field — NOT a nested `items` subcollection under each
    // category document. firestore.rules only has match blocks for these
    // exact two paths; a nested `menuCategories/{catId}/items/{itemId}` path
    // has no rule at all and would be denied by Firestore's fail-closed
    // default even if the collection name were fixed.
    _categoriesSub = _db
        .collection('merchants')
        .doc(_merchantId)
        .collection('menu_categories')
        .orderBy('position')
        .snapshots()
        .listen((catSnap) async {
      if (_merchantId != subscribedMerchantId) return;

      final cats = catSnap.docs.map((d) => MenuCategory.fromDoc(d)).toList();

      // Load items for each category — flat `menu_items` collection,
      // filtered by `categoryId`, not a per-category subcollection.
      for (final cat in cats) {
        final itemSnap = await _db
            .collection('merchants')
            .doc(subscribedMerchantId)
            .collection('menu_items')
            .where('categoryId', isEqualTo: cat.id)
            .orderBy('position')
            .get();
        cat.items = itemSnap.docs.map((d) => MenuItem.fromDoc(d)).toList();
      }

      // The merchant may have changed again while the item fetches above
      // were in flight — do not let a stale batch land.
      if (_merchantId != subscribedMerchantId) return;

      _categories = cats;
      notifyListeners();
    });
  }

  /// Cancels the active Firestore listener and clears all cached menu data.
  ///
  /// Called from AuthService.signOut() (wired in main.dart) so a different
  /// business signing in on this shared tablet never sees — or has its menu
  /// overwritten by — the previous partner's menu stream.
  void reset() {
    _categoriesSub?.cancel();
    _categoriesSub = null;
    _merchantId = null;
    _categories = [];
    _isLoading = false;
    notifyListeners();
  }

  // INSTANT toggle — writes to Firestore immediately, no save button
  Future<void> toggleItemAvailability(String categoryId, String itemId, bool available) async {
    if (_merchantId == null) return;
    await _db
        .collection('merchants')
        .doc(_merchantId)
        .collection('menu_items')
        .doc(itemId)
        .update({
      // The real field the consumer app filters on (food_menu_screen.dart:
      // `where('isAvailable', isEqualTo: true)`) is `isAvailable`, not
      // `available` — writing the wrong key meant this toggle changed
      // nothing a customer could ever see.
      'isAvailable': available,
      'availabilityUpdatedAt': FieldValue.serverTimestamp(),
    });
    // Local update for immediate UI feedback
    for (final cat in _categories) {
      if (cat.id == categoryId) {
        for (final item in cat.items) {
          if (item.id == itemId) {
            item.available = available;
          }
        }
      }
    }
    notifyListeners();
  }

  // Toggle entire category
  Future<void> toggleCategoryAvailability(String categoryId, bool available) async {
    if (_merchantId == null) return;

    final batch = _db.batch();
    final merchantRef = _db.collection('merchants').doc(_merchantId);

    // Update category
    final catRef = merchantRef.collection('menu_categories').doc(categoryId);
    batch.update(catRef, {'isAvailable': available});

    // Update all items in category — flat `menu_items` collection, not a
    // subcollection of the category doc (see _listenToMenu for why).
    for (final cat in _categories) {
      if (cat.id == categoryId) {
        for (final item in cat.items) {
          final itemRef = merchantRef.collection('menu_items').doc(item.id);
          batch.update(itemRef, {'isAvailable': available});
          item.available = available;
        }
        cat.available = available;
      }
    }

    await batch.commit();
    notifyListeners();
  }

  Future<void> addCategory(String name) async {
    if (_merchantId == null) return;
    await _db
        .collection('merchants')
        .doc(_merchantId)
        .collection('menu_categories')
        .add({
      'name': name,
      'isAvailable': true,
      'position': _categories.length,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> saveItem({
    required String categoryId,
    String? itemId,
    required String name,
    required String description,
    required double price,
    File? imageFile,
    String? libraryImageUrl,
    List<MenuModifier> modifiers = const [],
  }) async {
    if (_merchantId == null) return;

    String? imageUrl;
    if (imageFile != null) {
      final ref = _storage.ref('merchants/$_merchantId/menu/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(imageFile);
      imageUrl = await ref.getDownloadURL();
    } else if (libraryImageUrl != null && libraryImageUrl.isNotEmpty) {
      imageUrl = libraryImageUrl;
    }

    // Flat `menu_items` collection under the merchant, not a subcollection of
    // the category doc — see _listenToMenu for why.
    final itemRef = _db
        .collection('merchants')
        .doc(_merchantId)
        .collection('menu_items');

    final data = {
      'categoryId': categoryId,
      'name': name,
      'description': description,
      'price': price,
      'isAvailable': true,
      'modifiers': modifiers.map((m) => m.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (imageUrl != null) 'imageUrl': imageUrl,
    };

    if (itemId != null) {
      await itemRef.doc(itemId).update(data);
    } else {
      await itemRef.add({...data, 'position': 0, 'createdAt': FieldValue.serverTimestamp()});
    }
  }

  Future<void> deleteItem(String categoryId, String itemId) async {
    if (_merchantId == null) return;
    await _db
        .collection('merchants')
        .doc(_merchantId)
        .collection('menu_items')
        .doc(itemId)
        .delete();
  }
}
