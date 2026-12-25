import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/shell_controller.dart';
import 'account/order_details_screen.dart';
import 'account/orders_screen.dart';
import 'account/wishlist_screen.dart';
import 'auth/login_screen.dart';
import 'checkout/checkout_screen.dart';
import 'policies/policies_screen.dart';
import 'products/product_detail_screen.dart';
import 'products/product_list_screen.dart';
import 'reviews/reviews_screen.dart';
import 'search/search_screen.dart';

/// All navigation in one place, so screens don't need to know each other.
class AppRoutes {
  AppRoutes._();

  static Future<T?> push<T>(BuildContext context, Widget page) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

  static Future<void> openProduct(BuildContext context, String id, {ProductSummary? preview}) =>
      push(context, ProductDetailScreen(productId: id, preview: preview));

  static Future<void> openCategory(BuildContext context, {required String category, String? title}) =>
      push(context, ProductListScreen.category(category: category, title: title));

  static Future<void> openAllProducts(BuildContext context) => push(context, const ProductListScreen.all());

  static Future<void> openSearchResults(BuildContext context, String query) =>
      push(context, ProductListScreen.search(query: query));

  static Future<void> openSearch(BuildContext context) => push(context, const SearchScreen());

  /// My Orders (asks for a login first).
  static Future<void> openOrders(BuildContext context) async {
    if (!await ensureLoggedIn(context, reason: 'Please login to see your orders')) return;
    if (context.mounted) await push(context, const OrdersScreen());
  }

  static Future<void> openOrder(BuildContext context, String orderId) =>
      push(context, OrderDetailsScreen(orderId: orderId));

  static Future<void> openCheckout(BuildContext context) => push(context, const CheckoutScreen());

  static Future<void> openWishlist(BuildContext context) => push(context, const WishlistScreen());

  /// Reviews page (website /reviews?productId=…&write=true).
  static Future<void> openReviews(BuildContext context, {String? productId, String? productName, bool write = false}) =>
      push(context, ReviewsScreen(productId: productId, productName: productName, openWriter: write));

  static Future<void> openPolicies(BuildContext context) => push(context, const PoliciesScreen());

  static Future<void> openPolicy(BuildContext context, String slug) => push(context, PolicyDetailScreen(slug: slug));

  /// Closes every pushed page and switches the bottom-navigation tab.
  static void goToTab(BuildContext context, ShellTab tab) {
    final navigator = Navigator.of(context);
    final shell = context.read<ShellController>();
    navigator.popUntil((r) => r.isFirst);
    shell.goTo(tab);
  }

  static void goToCart(BuildContext context) => goToTab(context, ShellTab.cart);

  /// Shows the login screen if needed. Returns true when the user is logged in.
  static Future<bool> ensureLoggedIn(BuildContext context, {String? reason}) async {
    if (context.read<AuthProvider>().isLoggedIn) return true;
    await push<bool>(context, LoginScreen(reason: reason));
    return context.mounted && context.read<AuthProvider>().isLoggedIn;
  }
}
