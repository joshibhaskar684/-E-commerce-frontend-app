import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'providers/address_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/checkout_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/reviews_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/shell_controller.dart';
import 'providers/wishlist_provider.dart';
import 'screens/shell/main_shell.dart';

class QuickApp extends StatelessWidget {
  const QuickApp({super.key, required this.prefs, required this.settings, required this.auth});

  final SharedPreferences prefs;
  final SettingsProvider settings;
  final AuthProvider auth;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => ShellController()),
        ChangeNotifierProvider(create: (_) => ReviewsProvider()),
        // Everything below follows the login state: loaded on login,
        // cleared on logout (website: data keyed by the JWT user).
        ChangeNotifierProxyProvider<AuthProvider, CartProvider>(
          create: (_) => CartProvider(),
          update: (_, auth, cart) => cart!..onAuthChanged(auth.isLoggedIn),
        ),
        ChangeNotifierProxyProvider<AuthProvider, WishlistProvider>(
          create: (_) => WishlistProvider(prefs),
          update: (_, auth, wishlist) => wishlist!..onAuthChanged(auth.storageId),
        ),
        ChangeNotifierProxyProvider<AuthProvider, AddressProvider>(
          create: (_) => AddressProvider(prefs),
          update: (_, auth, addresses) => addresses!..onAuthChanged(auth.storageId),
        ),
        ChangeNotifierProxyProvider<AuthProvider, OrdersProvider>(
          create: (_) => OrdersProvider(),
          update: (_, auth, orders) => orders!..onAuthChanged(auth.isLoggedIn),
        ),
        ChangeNotifierProxyProvider<AuthProvider, CheckoutProvider>(
          create: (_) => CheckoutProvider(),
          update: (_, auth, checkout) => checkout!..onAuthChanged(auth.isLoggedIn),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) => MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: settings.themeMode,
          home: const MainShell(),
        ),
      ),
    );
  }
}
