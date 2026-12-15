/// GoOuts Partner Core
///
/// Shared by GoOuts Terminal, the locked down kitchen device, and GoOuts
/// Business, the owner facing phone and web application.
///
/// WHY THIS PACKAGE EXISTS
/// Two copies of order_model.dart would drift within a month, and the drift
/// would surface as an order that reads differently on the terminal and in the
/// owner's history. Anything both apps need lives here, once.
///
/// Firestore collections used — corrected 11 September 2026 to match the
/// real, live collections (see firestore.rules, the consumer app's food
/// ordering flow, and admin_panel/functions/food_orders.js). The previous
/// version of this comment documented `menuCategories` / `items` /
/// `foodOrders` as if they were correct; those names do not exist anywhere
/// else in the codebase and every read/write against them was silently
/// empty or permission-denied.
///   merchants  merchants/{id}/menu_categories  merchants/{id}/menu_items
///   food_orders  food_images
library goouts_partner_core;

export 'src/models/menu_model.dart';
export 'src/models/order_model.dart';
export 'src/services/auth_service.dart';
export 'src/services/menu_service.dart';
export 'src/services/order_service.dart';
export 'src/theme/goouts_dark_theme.dart';
