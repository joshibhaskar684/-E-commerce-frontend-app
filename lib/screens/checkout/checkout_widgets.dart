import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/payment.dart';
import '../../widgets/shop_widgets.dart';

/// One checkout step (website: StepCard) — numbered header, "Change" button
/// once done, body only while active.
class StepCard extends StatelessWidget {
  const StepCard({
    super.key,
    required this.number,
    required this.title,
    required this.active,
    required this.done,
    required this.child,
    this.summary,
    this.onChange,
    this.headerExtra,
  });

  final int number;
  final String title;
  final bool active;
  final bool done;
  final String? summary;
  final VoidCallback? onChange;
  final Widget? headerExtra;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: active ? AppColors.brandYellow : scheme.outlineVariant,
          width: active ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? scheme.onSurface
                        : active
                            ? AppColors.brandYellow
                            : scheme.surfaceContainerHigh,
                  ),
                  child: done
                      ? Icon(Icons.check_rounded, size: 18, color: scheme.surface)
                      : Text(
                          '$number',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.black : scheme.onSurfaceVariant,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: t.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: !active && !done ? scheme.onSurfaceVariant : null,
                        ),
                      ),
                      if (summary != null)
                        Text(
                          summary!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                if (done && onChange != null)
                  OutlinedButton(
                    onPressed: onChange,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Change'),
                  )
                else
                  ?headerExtra,
              ],
            ),
          ),
          if (active) ...[
            const Divider(),
            Padding(padding: const EdgeInsets.all(14), child: child),
          ],
        ],
      ),
    );
  }
}

/// "Apply coupon" card (website checkout sidebar).
class CouponCard extends StatefulWidget {
  const CouponCard({super.key, required this.applied, required this.onApply, required this.onRemove, this.enabled = true});

  final AppliedCoupon? applied;

  /// Returns true when the code was accepted (the field is then cleared).
  final bool Function(String code) onApply;
  final VoidCallback onRemove;
  final bool enabled;

  @override
  State<CouponCard> createState() => _CouponCardState();
}

class _CouponCardState extends State<CouponCard> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _apply() {
    if (_code.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    if (widget.onApply(_code.text)) _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final applied = widget.applied;
    return SectionCard(
      title: 'Apply coupon',
      icon: Icons.local_offer_outlined,
      child: applied != null
          ? Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              decoration: BoxDecoration(
                color: Tone.yellow.background(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.brandYellow.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(applied.code, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                        Text(applied.description, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: widget.enabled ? widget.onRemove : null,
                    child: const Text('Remove'),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _code,
                        enabled: widget.enabled,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _apply(),
                        decoration: const InputDecoration(
                          hintText: 'Enter coupon code',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: widget.enabled ? _apply : null,
                      child: const Text('Apply'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Try QUICK50 or WELCOME10', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ],
            ),
    );
  }
}
