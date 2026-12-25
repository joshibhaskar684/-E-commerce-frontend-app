import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../models/address.dart';
import '../../providers/address_provider.dart';
import '../../widgets/state_views.dart';

/// "Add a new delivery address" form (website: checkout page, step 1).
/// Saves through [AddressProvider] and returns the new address via [onSaved].
class AddressForm extends StatefulWidget {
  const AddressForm({
    super.key,
    required this.onSaved,
    this.onCancel,
    this.initialName = '',
    this.initialPhone = '',
  });

  final ValueChanged<SavedAddress> onSaved;

  /// Shown as a "Cancel" button (only when there are other addresses).
  final VoidCallback? onCancel;
  final String initialName;
  final String initialPhone;

  @override
  State<AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<AddressForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  late final _phone = TextEditingController(text: _lastTenDigits(widget.initialPhone));
  final _pincode = TextEditingController();
  final _street = TextEditingController();
  final _house = TextEditingController();
  final _city = TextEditingController();
  final _landmark = TextEditingController();
  String _state = 'Delhi NCR';
  String _type = 'HOME';
  bool _saving = false;

  /// Website: mobileno.replace(/\D/g, '').slice(-10)
  static String _lastTenDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _pincode, _street, _house, _city, _landmark]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showAppSnack(context, 'Please fill all required address fields');
      return;
    }
    setState(() => _saving = true);
    try {
      final address = context.read<AddressProvider>().add(
            fullName: _name.text,
            phoneNumber: _phone.text,
            pincode: _pincode.text,
            houseNumber: _house.text,
            street: _street.text,
            city: _city.text,
            state: _state,
            landmark: _landmark.text,
            addressType: _type,
          );
      widget.onSaved(address);
    } on AddressException catch (e) {
      showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget field(
      String label,
      TextEditingController c, {
      String? hint,
      TextInputType? keyboard,
      int? maxLength,
      bool digitsOnly = false,
      bool optional = false,
      String? Function(String?)? validator,
      TextCapitalization caps = TextCapitalization.words,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            controller: c,
            enabled: !_saving,
            keyboardType: keyboard,
            textCapitalization: caps,
            textInputAction: TextInputAction.next,
            maxLength: maxLength,
            inputFormatters: digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
            validator: optional ? null : (validator ?? _required),
            decoration: InputDecoration(labelText: label, hintText: hint, counterText: ''),
          ),
        );

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.place_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Add a new delivery address', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (widget.onCancel != null)
                IconButton(
                  tooltip: 'Close address form',
                  onPressed: _saving ? null : widget.onCancel,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
            ],
          ),
          const SizedBox(height: 12),
          field('Full name *', _name, hint: 'e.g. John Doe'),
          field(
            '10-digit mobile number *',
            _phone,
            hint: 'e.g. 9876543210',
            keyboard: TextInputType.phone,
            maxLength: 10,
            digitsOnly: true,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return 'Required';
              return RegExp(r'^\d{10}$').hasMatch(s) ? null : 'Please enter a valid 10-digit mobile number';
            },
          ),
          field(
            'Pincode *',
            _pincode,
            hint: 'e.g. 110001',
            keyboard: TextInputType.number,
            maxLength: 6,
            digitsOnly: true,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return 'Required';
              return RegExp(r'^\d{6}$').hasMatch(s) ? null : 'Please enter a valid 6-digit pincode';
            },
          ),
          field('Locality / area *', _street, hint: 'e.g. Connaught Place'),
          field('Flat, house no., building, company, apartment *', _house, hint: 'e.g. Flat 301, Tower 2, Green Heights'),
          field('City / district *', _city, hint: 'e.g. New Delhi'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: _state,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'State *'),
              items: [for (final s in indianStates) DropdownMenuItem(value: s, child: Text(s))],
              onChanged: _saving ? null : (v) => setState(() => _state = v ?? _state),
            ),
          ),
          field('Landmark (optional)', _landmark, hint: 'e.g. Near Metro Gate', optional: true),
          Text('Address type',
              style: t.labelMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (id, label, hint) in const [('HOME', 'Home', 'All day delivery'), ('WORK', 'Work', '10 AM - 5 PM')])
                ChoiceChip(
                  showCheckmark: false,
                  selected: _type == id,
                  selectedColor: AppColors.brandYellow,
                  onSelected: _saving ? null : (_) => setState(() => _type = id),
                  label: Text.rich(TextSpan(children: [
                    TextSpan(
                      text: label,
                      style: TextStyle(fontWeight: FontWeight.w600, color: _type == id ? Colors.black : null),
                    ),
                    TextSpan(
                      text: ' · $hint',
                      style: TextStyle(
                        fontSize: 12,
                        color: _type == id ? Colors.black.withValues(alpha: 0.7) : scheme.onSurfaceVariant,
                      ),
                    ),
                  ])),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save and deliver here'),
                ),
              ),
              if (widget.onCancel != null) ...[
                const SizedBox(width: 12),
                OutlinedButton(onPressed: _saving ? null : widget.onCancel, child: const Text('Cancel')),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
