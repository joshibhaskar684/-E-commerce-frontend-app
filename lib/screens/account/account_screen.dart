import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/quick_logo.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/state_views.dart';
import '../ai/ai_chat_screen.dart';
import '../auth/signup_screen.dart';
import '../routes.dart';
import 'server_settings_screen.dart';

/// Account / profile (website: app/(public)/(account)/account/profile/page.jsx).
/// Data: GET /auth/profile
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final wishCount = context.select<WishlistProvider, int>((w) => w.count);

    final firstName = (auth.name ?? '').trim().split(RegExp(r'\s+')).first;

    return Scaffold(
      appBar: AppBar(title: const Text('My Account')),
      body: RefreshIndicator(
        onRefresh: auth.isLoggedIn ? auth.loadProfile : () async {},
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const PromoStrip(icon: Icons.person_outline_rounded, text: 'Your orders, cart and wishlist in one place'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (auth.isLoggedIn) ...[
                    Text(
                      firstName.isNotEmpty ? 'Welcome back, $firstName' : 'Manage your details and orders',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    const _ProfileCard(),
                    const SizedBox(height: 16),
                    const _PersonalInfo(),
                  ] else
                    const _GuestCard(),
                  const SizedBox(height: 20),
                  _Group(
                    title: 'Shortcuts',
                    children: [
                      _Shortcut(
                        icon: Icons.inventory_2_outlined,
                        title: 'My Orders',
                        subtitle: 'Track, cancel or reorder',
                        onTap: () => AppRoutes.openOrders(context),
                      ),
                      _Shortcut(
                        icon: Icons.shopping_bag_outlined,
                        title: 'My Cart',
                        subtitle: 'Review items and check out',
                        onTap: () => AppRoutes.goToCart(context),
                      ),
                      _Shortcut(
                        icon: Icons.favorite_border_rounded,
                        title: 'Wishlist',
                        subtitle: 'Products you saved for later',
                        badge: wishCount,
                        onTap: () => AppRoutes.openWishlist(context),
                      ),
                      _Shortcut(
                        icon: Icons.help_outline_rounded,
                        title: 'Help & Policies',
                        subtitle: 'Returns, refunds and shipping',
                        onTap: () => AppRoutes.openPolicies(context),
                      ),
                      _Shortcut(
                        icon: Icons.auto_awesome_outlined,
                        title: 'Ask AI',
                        subtitle: 'Chat with Ayira AI',
                        onTap: () => AppRoutes.push(context, const AiChatScreen()),
                        last: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _Group(
                    title: 'Settings',
                    children: [
                      ListTile(
                        leading: const Icon(Icons.dark_mode_outlined),
                        title: const Text('Theme'),
                        subtitle: Text(switch (settings.themeMode) {
                          ThemeMode.system => 'System default',
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                        }),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _pickTheme(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.dns_outlined),
                        title: const Text('Server settings'),
                        subtitle: Text(settings.baseUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => AppRoutes.push(context, const ServerSettingsScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Group(
                    title: 'Help & info',
                    children: [
                      ListTile(
                        leading: const Icon(Icons.support_agent_rounded),
                        title: const Text('Help center'),
                        subtitle: const Text('Chat with Ayira AI'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => AppRoutes.push(context, const AiChatScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.policy_outlined),
                        title: const Text('Policies'),
                        subtitle: const Text('Privacy, returns, shipping, terms'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => AppRoutes.openPolicies(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.info_outline_rounded),
                        title: const Text('About Quick'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showAboutDialog(
                          context: context,
                          applicationName: 'Quick',
                          applicationVersion: '1.0.0',
                          applicationIcon: const QuickLogo(height: 48),
                          applicationLegalese: 'Modern full-stack ecommerce platform.\nWebsite: ${AppConfig.websiteUrl}',
                        ),
                      ),
                    ],
                  ),
                  if (auth.isLoggedIn) ...[
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        side: BorderSide(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5)),
                      ),
                      onPressed: () => _confirmLogout(context),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Logout'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTheme(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final mode = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) => SafeArea(
        child: RadioGroup<ThemeMode>(
          groupValue: settings.themeMode,
          onChanged: (v) => Navigator.pop(context, v),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile(value: ThemeMode.system, title: Text('System default')),
              RadioListTile(value: ThemeMode.light, title: Text('Light')),
              RadioListTile(value: ThemeMode.dark, title: Text('Dark')),
              SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (mode != null) settings.setThemeMode(mode);
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to see your cart and orders.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Logout')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AuthProvider>().logout();
      if (context.mounted) showAppSnack(context, 'You have been logged out.');
    }
  }
}

class _GuestCard extends StatelessWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.brandYellow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const QuickLogo(symbolOnly: true, height: 40),
          const SizedBox(height: 14),
          Text('Welcome to Quick',
              style: t.titleLarge?.copyWith(color: AppColors.navy, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Log in to track orders, manage your cart and check out faster.',
              style: t.bodyMedium?.copyWith(color: AppColors.navy.withValues(alpha: 0.8))),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
                  onPressed: () => AppRoutes.ensureLoggedIn(context),
                  child: const Text('Login'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    side: const BorderSide(color: AppColors.navy, width: 1.4),
                  ),
                  onPressed: () => AppRoutes.push(context, const SignupScreen()),
                  child: const Text('Sign up'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final email = auth.email;

    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.brandYellow,
              foregroundColor: Colors.black,
              child: (auth.name ?? '').trim().isEmpty
                  ? const Icon(Icons.person_outline_rounded, size: 28)
                  : Text(initialsOf(auth.name), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    auth.name ?? (auth.profileLoading ? 'Loading…' : 'Your account'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if ((email ?? '').isNotEmpty)
                    Text(email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  TonePill(label: auth.roleLabel, icon: Icons.verified_user_outlined, small: true),
                ],
              ),
            ),
            if (auth.profileLoading)
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
      ),
    );
  }
}

/// "Personal information" list (website profile page).
class _PersonalInfo extends StatelessWidget {
  const _PersonalInfo();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final p = auth.profile;
    final failed = auth.profileError != null && p == null;

    final details = [
      (Icons.person_outline_rounded, 'Full name', p?.name),
      (Icons.mail_outline_rounded, 'Email address', p?.email ?? auth.email),
      (Icons.phone_outlined, 'Mobile number', p?.mobileno),
    ];

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Text('Personal information', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          const Divider(height: 1),
          if (failed)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(Icons.error_outline_rounded, color: scheme.error),
                  const SizedBox(height: 8),
                  const Text("Couldn't load your profile", style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Check your connection or log in again.',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: auth.loadProfile, child: const Text('Try again')),
                ],
              ),
            )
          else
            for (final (i, (icon, label, value)) in details.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.surfaceContainerHigh,
                  child: Icon(icon, size: 18, color: scheme.onSurfaceVariant),
                ),
                title: Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                subtitle: Text(
                  (value ?? '').isEmpty ? (auth.profileLoading ? 'Loading…' : 'Not provided') : value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (value ?? '').isEmpty
                      ? TextStyle(color: scheme.onSurfaceVariant)
                      : TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurface),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListTile(
          leading: Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: AppColors.brandYellow, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.black, size: 20),
            ),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
        if (!last) const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
          ),
        ),
        Card(child: Column(children: children)),
      ],
    );
  }
}
