import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Small building blocks shared by the cart, checkout, orders, wishlist and
/// reviews screens, so they look the same as the website pages.

/// Yellow strip at the top of a page (website: `bg-yellow-400` promo strip).
class PromoStrip extends StatelessWidget {
  const PromoStrip({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.brandYellow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: Colors.black),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w500, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Colour families used for status pills (green = done, red = cancelled …).
enum Tone { green, red, yellow, grey, blue }

extension ToneColors on Tone {
  Color foreground(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (this) {
      Tone.green => dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
      Tone.red => dark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
      Tone.yellow => dark ? const Color(0xFFFDE047) : const Color(0xFF854D0E),
      Tone.blue => dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
      Tone.grey => Theme.of(context).colorScheme.onSurface,
    };
  }

  Color background(BuildContext context) => switch (this) {
        Tone.grey => Theme.of(context).colorScheme.surfaceContainerHigh,
        Tone.yellow => (Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFFEAB308).withValues(alpha: 0.16)
            : const Color(0xFFFEF9C3)),
        _ => foreground(context).withValues(alpha: 0.12),
      };
}

/// Rounded status label, e.g. "Delivered", "Payment pending", "Default".
class TonePill extends StatelessWidget {
  const TonePill({super.key, required this.label, this.icon, this.tone = Tone.grey, this.small = false});

  final String label;
  final IconData? icon;
  final Tone tone;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final fg = tone.foreground(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: small ? 2 : 4),
      decoration: BoxDecoration(color: tone.background(context), borderRadius: BorderRadius.circular(100)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: small ? 12 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: small ? 11 : 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// "100% Safe Payments · Fast Delivery · 7 Days Return" row.
class TrustBadges extends StatelessWidget {
  const TrustBadges({super.key});

  static const _items = [
    (Icons.verified_user_outlined, '100% Safe Payments'),
    (Icons.local_shipping_outlined, 'Fast Delivery'),
    (Icons.replay_rounded, '7 Days Return'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (i, (icon, label)) in _items.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(color: AppColors.brandYellow, shape: BoxShape.circle),
                    child: Icon(icon, size: 17, color: Colors.black),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

const starColor = Color(0xFFF5B000);

/// Read-only stars; supports half stars (4.5 → ★★★★½).
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.rating, this.size = 16});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final empty = Theme.of(context).colorScheme.outline;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i
                ? Icons.star_rounded
                : rating >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: size,
            color: rating >= i - 0.5 ? starColor : empty,
          ),
      ],
    );
  }
}

/// Tappable 1–5 star input.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.onChanged, this.size = 34});

  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final empty = Theme.of(context).colorScheme.outline;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var s = 1; s <= 5; s++)
          Semantics(
            button: true,
            label: '$s star${s > 1 ? 's' : ''}',
            child: InkResponse(
              onTap: () => onChanged(s),
              radius: size * 0.7,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  s <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size,
                  color: s <= value ? starColor : empty,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Card with a title row, like the bordered sections on the website.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.icon,
    this.trailing,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final Widget child;
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
                  Expanded(child: Text(title!, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Label on the left, value on the right (summary and invoice rows).
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.valueColor, this.bold = false});

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: bold
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                fontSize: bold ? 17 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
