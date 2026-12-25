import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/policies.dart';
import '../../widgets/state_views.dart';

/// "Our Policies" index (website: app/(public)/policy/page.jsx).
class PoliciesScreen extends StatelessWidget {
  const PoliciesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Policies')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text('Our Policies', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, height: 1.45),
              children: const [
                TextSpan(text: 'Everything you need to know about shopping with '),
                TextSpan(text: 'Quick', style: TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(
                  text: ' — how we handle your data, your orders, and your money. Pick a policy below to read it in full.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final p in Policy.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(p.description),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => PolicyDetailScreen(slug: p.slug))),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Text.rich(
            TextSpan(
              style: t.bodyMedium,
              children: [
                const TextSpan(text: 'Still not sure about something? Write to us at '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    onTap: () => _openEmail(context),
                    child: const Text(supportEmail,
                        style: TextStyle(fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
                  ),
                ),
                const TextSpan(text: ' and we will get back to you.'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _openEmail(BuildContext context) async {
  final ok = await launchUrl(Uri(scheme: 'mailto', path: supportEmail));
  if (!ok && context.mounted) showAppSnack(context, 'No email app found. Write to $supportEmail');
}

Future<void> _openSite(BuildContext context) async {
  final ok = await launchUrl(Uri.parse(siteUrl), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showAppSnack(context, 'Could not open $siteUrl');
}

/// One policy page (website: `app/(public)/policy/<slug>/page.jsx`).
class PolicyDetailScreen extends StatelessWidget {
  const PolicyDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context) {
    final policy = Policy.bySlug(slug);
    if (policy == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Policy')),
        body: const EmptyState(icon: Icons.description_outlined, title: 'Policy not found'),
      );
    }
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final body = t.bodyMedium?.copyWith(height: 1.5);

    return Scaffold(
      appBar: AppBar(title: Text(policy.title)),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
          children: [
            Text(policy.title, style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Last Updated: ${DateFormat('d/M/yyyy').format(DateTime.now())}',
                style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 14),
            Text(policy.intro, style: body),
            for (final section in policy.sections) ...[
              const SizedBox(height: 22),
              Text(section.title, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              for (final block in section.blocks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: block.isLink
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(padding: EdgeInsets.zero),
                            onPressed: () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute(builder: (_) => PolicyDetailScreen(slug: block.linkSlug!)),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                            label: Text(block.text),
                          ),
                        )
                      : block.isList
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final item in block.items)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6, left: 4),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(top: 8, right: 10),
                                          child: Container(
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(color: scheme.onSurface, shape: BoxShape.circle),
                                          ),
                                        ),
                                        Expanded(child: Text(item, style: body)),
                                      ],
                                    ),
                                  ),
                              ],
                            )
                          : Text(block.text, style: body),
                ),
            ],
            const SizedBox(height: 22),
            Text(policy.contactTitle, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(policy.contactLabel, style: body),
            const SizedBox(height: 10),
            Card(
              color: scheme.surfaceContainerLow,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.mail_outline_rounded),
                    title: const Text('Email'),
                    subtitle: const Text(supportEmail),
                    onTap: () => _openEmail(context),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.language_rounded),
                    title: const Text('Website'),
                    subtitle: const Text(siteUrl),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () => _openSite(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
