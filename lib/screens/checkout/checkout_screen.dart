import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/address.dart';
import '../../models/cart.dart';
import '../../models/order.dart';
import '../../models/payment.dart';
import '../../providers/address_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/checkout_provider.dart';
import '../../providers/orders_provider.dart';
import '../../services/razorpay_checkout.dart';
import '../../widgets/net_image.dart';
import '../../widgets/shop_widgets.dart';
import '../../widgets/state_views.dart';
import '../cart/price_details_card.dart';
import '../routes.dart';
import 'address_form.dart';
import 'checkout_widgets.dart';
import 'order_success_screen.dart';

/// A cart line exactly as it is sent to POST /order (website: orderLines).
class _Line {
  _Line(this.item)
      : price = Coupons.round2(item.unitPrice),
        quantity = item.quantity;

  final CartItem item;
  final double price;
  final int quantity;

  double get lineTotal => Coupons.round2(price * quantity);
}

/// Price calculation of the website checkout page.
class _Totals {
  factory _Totals(Cart cart, AppliedCoupon? coupon) {
    final lines = cart.items.map(_Line.new).toList();
    final summary = cart.effectiveSummary;
    final subTotal = Coupons.round2(lines.fold<double>(0, (s, l) => s + l.lineTotal));
    final discount = Coupons.round2((summary.discount ?? 0) + (coupon?.discountAmount ?? 0));
    final tax = Coupons.round2(summary.tax ?? 0);
    return _Totals._(
      lines: lines,
      subTotal: subTotal,
      discount: discount,
      tax: tax,
      total: max(0, Coupons.round2(subTotal - discount + tax)),
      itemCount: lines.fold(0, (s, l) => s + l.quantity),
    );
  }

  const _Totals._({
    required this.lines,
    required this.subTotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.itemCount,
  });

  final List<_Line> lines;
  final double subTotal;
  final double discount; // cart discount + coupon
  final double tax;
  final double total;
  final int itemCount;
}

/// Checkout in 3 steps — address, review, payment (website:
/// app/(public)/(account)/account/checkout/page.jsx).
///
/// POST /order creates the order, POST /payment/initiate creates the Razorpay
/// order, Razorpay Checkout collects the money and POST /payment/verify
/// confirms it. Cash on Delivery only creates the order and clears the cart.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _stepKeys = [GlobalKey(), GlobalKey(), GlobalKey()];
  final _captchaInput = TextEditingController();
  final _random = Random();
  final _razorpay = const RazorpayCheckout();

  late final AuthProvider _auth;
  late final CartProvider _cart;
  late final AddressProvider _addresses;
  late final CheckoutProvider _checkout;
  late final OrdersProvider _orders;
  ScaffoldMessengerState? _messenger;

  int _step = 1;
  String? _selectedAddressId;
  bool _showForm = false;
  bool _initialLoading = true;
  PayOption _pay = PayOption.upi;
  AppliedCoupon? _coupon;
  String _captcha = '482';
  bool _processing = false;
  bool _completed = false;

  /// Website: today + 3 days, "Mon, 28 Dec".
  final String _deliveryLabel = DateFormat('EEE, d MMM')
      .format(DateTime.now().add(const Duration(days: OrderLabels.estimatedDeliveryDays)));

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    _cart = context.read<CartProvider>();
    _addresses = context.read<AddressProvider>();
    _checkout = context.read<CheckoutProvider>();
    _orders = context.read<OrdersProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    _captchaInput.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    // A finished order left over from an earlier visit must not be reused.
    _checkout.discardFinished();
    await Future.wait([
      _cart.flushPending().then((_) => _cart.fetch()),
      _addresses.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _initialLoading = false;
      _selectedAddressId ??= _addresses.defaultAddress?.id;
      // First-time buyers have no saved address: open the form straight away.
      if (_addresses.addresses.isEmpty) _showForm = true;
    });
  }

  void _snack(String message) {
    _messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 4)));
  }

  SavedAddress? get _selectedAddress => _addresses.byId(_selectedAddressId) ?? _addresses.defaultAddress;

  void _goToStep(int step) {
    setState(() => _step = step);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _stepKeys[step - 1].currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.02);
      }
    });
  }

  void _refreshCaptcha() {
    setState(() => _captcha = '${100 + _random.nextInt(900)}');
    _captchaInput.clear();
  }

  /// Identifies what an order was built from; a different key means a new order.
  String _orderKey(SavedAddress? address, _Totals totals) {
    final lines = totals.lines.map((l) => '${l.item.productId}:${l.quantity}:${l.price}').join(',');
    return '${address?.id}|${_pay == PayOption.cod ? 'COD' : 'ONLINE'}|${_coupon?.code ?? ''}|$lines';
  }

  bool _applyCoupon(String raw, double subTotal) {
    final coupon = Coupons.apply(raw, subTotal);
    if (coupon == null) {
      _snack('Invalid coupon code. Try QUICK50 or WELCOME10');
      return false;
    }
    setState(() => _coupon = coupon);
    _snack(switch (coupon.code) {
      'QUICK50' => 'Coupon QUICK50 applied! ${formatPrice(coupon.discountAmount)} saved.',
      'WELCOME10' => 'Coupon WELCOME10 applied! 10% saved.',
      _ => 'Coupon ${coupon.code} applied!',
    });
    return true;
  }

  void _removeCoupon() {
    setState(() => _coupon = null);
    _snack('Coupon removed');
  }

  /// Backend CreateOrderRequestDTO, same fields as the website.
  Map<String, dynamic> _orderBody(SavedAddress address, _Totals totals, PayOption method) => {
        'paymentMethod': method.backend,
        'discountAmount': totals.discount,
        'shippingCharge': 0,
        'taxAmount': totals.tax,
        'addressSnapshot': address.toOrderSnapshot(),
        'items': [
          for (final l in totals.lines)
            {
              'productId': l.item.productId,
              'productName': l.item.productName,
              'productImages': (l.item.productImage ?? '').isEmpty ? <String>[] : [l.item.productImage],
              'price': l.price,
              'originalPrice': l.price,
              'quantity': l.quantity,
              'discountAmount': 0,
              'subtotal': l.lineTotal,
            },
        ],
      };

  Map<String, dynamic> _razorpayOptions(Order order, PaymentInfo payment, PayOption method, SavedAddress address) {
    final amount = payment.totalAmount ?? order.payable;
    final name = (_auth.name ?? '').trim().isNotEmpty ? _auth.name!.trim() : address.fullName;
    final email = (_auth.email ?? '').trim();
    final contact = address.phoneNumber.isNotEmpty ? address.phoneNumber : (_auth.profile?.mobileno ?? '');
    return {
      'key': payment.razorpayKeyId,
      'amount': (amount * 100).round(), // paise
      'currency': payment.currency,
      'order_id': payment.gatewayOrderId,
      'name': 'Quick',
      'description': 'Order #${order.displayNumber}',
      'image': '${AppConfig.websiteUrl}/QuickLogo.png',
      'prefill': {
        if (name.isNotEmpty) 'name': name,
        if (email.contains('@')) 'email': email,
        if (contact.isNotEmpty) 'contact': contact,
        'method': ?method.razorpayMethod,
      },
      'notes': {'orderId': order.id, 'orderNumber': order.orderNumber ?? ''},
      'theme': {'color': '#2874f0'},
    };
  }

  /// handlePlaceOrder on the website.
  Future<void> _placeOrder() async {
    if (_processing) return;
    if (!_auth.isLoggedIn) {
      _snack('Please login first to place an order');
      return;
    }
    final cart = _cart.cart;
    if (cart == null || cart.items.isEmpty) {
      _snack('Your cart is empty');
      return;
    }
    final address = _selectedAddress;
    if (address == null) {
      _snack('Please select a delivery address');
      _goToStep(1);
      return;
    }
    final method = _pay;
    if (method == PayOption.cod && _captchaInput.text.trim() != _captcha) {
      _snack('Incorrect captcha code. Please re-enter.');
      _refreshCaptcha();
      return;
    }

    final totals = _Totals(cart, _coupon);
    setState(() => _processing = true);
    _checkout.stage = method == PayOption.cod ? CheckoutStage.placingCod : CheckoutStage.creatingOrder;
    try {
      final order = await _checkout.ensureOrder(
        key: _orderKey(address, totals),
        body: _orderBody(address, totals, method),
      );

      if (method == PayOption.cod) {
        try {
          await _cart.clear(); // website: ClearCartRequest (silent)
        } catch (_) {}
        _finish('Order placed successfully! 🎉');
        return;
      }

      final payment = await _checkout.ensurePayment(order, method);
      if (!payment.canOpenCheckout) {
        _snack('Online payment is not available right now. Please try again later.');
        return;
      }
      _checkout.stage = CheckoutStage.awaitingRazorpay;
      final result = await _razorpay.open(_razorpayOptions(order, payment, method, address));
      await _onRazorpayResult(result, order, payment, method);
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (!_completed) {
        _checkout.stage = CheckoutStage.idle;
        if (mounted) setState(() => _processing = false);
      }
    }
  }

  Future<void> _onRazorpayResult(RazorpayResult result, Order order, PaymentInfo payment, PayOption method) async {
    switch (result) {
      case RazorpaySuccess(:final paymentId, :final orderId, :final signature):
        final verified = await _checkout.verify(
          order: order,
          method: method,
          razorpayOrderId: orderId ?? payment.gatewayOrderId,
          razorpayPaymentId: paymentId,
          razorpaySignature: signature,
        );
        if (verified) {
          _finish('Payment successful! Your order is confirmed.');
          return;
        }

        // Verification call failed: ask the backend (which asks Razorpay) a few times.
        final status = await _checkout.waitForConfirmation(order.id, stillWanted: () => mounted);
        if (status == 'SUCCESS') {
          _finish('Payment successful! Your order is confirmed.');
          return;
        }
        _snack(status == 'FAILED'
            ? 'We could not verify this payment. Please contact support with order #${order.displayNumber}.'
            : 'We are still confirming your payment. Please check My Orders in a few minutes before paying again.');

      case RazorpayFailure(:final cancelled, :final message):
        _snack(cancelled ? 'Payment not completed. Your order is saved, you can retry the payment.' : message);
        await _checkPaidAnyway(order);

      case RazorpayExternalWallet():
        _snack('Payment not completed. Your order is saved, you can retry the payment.');
        await _checkPaidAnyway(order);
    }
  }

  /// The window was closed, but the money may still have gone through.
  Future<void> _checkPaidAnyway(Order order) async {
    if (await _checkout.pollOnce(order.id) == 'SUCCESS') {
      _finish('Payment received! Your order is confirmed.');
    }
  }

  /// finishCheckout on the website: refresh the cart, show the success page.
  void _finish(String message) {
    _completed = true;
    final order = _checkout.order;
    _cart.fetch();
    if (order != null) _orders.remember(order);
    _checkout.reset();
    if (mounted && order != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OrderSuccessScreen(order: order)));
    }
    _snack(message);
  }

  @override
  Widget build(BuildContext context) {
    if (!context.select<AuthProvider, bool>((a) => a.isLoggedIn)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Please login first to place an order',
          actionLabel: 'Login / Sign up',
          onAction: () => AppRoutes.ensureLoggedIn(context),
        ),
      );
    }

    final cartProvider = context.watch<CartProvider>();
    final addresses = context.watch<AddressProvider>();
    final checkout = context.watch<CheckoutProvider>();
    final cart = cartProvider.cart;

    if (cart == null || (_initialLoading && cartProvider.loading && cart.items.isEmpty)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: cartProvider.error != null && !cartProvider.loading
            ? ErrorView(error: cartProvider.error!, onRetry: cartProvider.fetch)
            : const Center(child: CircularProgressIndicator()),
      );
    }
    if (cart.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: EmptyState(
          icon: Icons.shopping_bag_outlined,
          title: 'Your cart is empty',
          message: 'Add products to your cart to check out.',
          actionLabel: 'Back to cart',
          onAction: () => Navigator.pop(context),
        ),
      );
    }

    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final totals = _Totals(cart, _coupon);
    final address = addresses.byId(_selectedAddressId) ?? addresses.defaultAddress;
    final key = _orderKey(address, totals);
    final hasPending = !_completed && checkout.hasPendingPayment(key);

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const PromoStrip(icon: Icons.lock_outline_rounded, text: 'Secure checkout · Payments protected by Razorpay'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${totals.itemCount} ${totals.itemCount == 1 ? 'item' : 'items'} · 3 quick steps to place your order',
                          style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _processing ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text('Back to cart'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // ── Step 1: delivery address ──
                  StepCard(
                    key: _stepKeys[0],
                    number: 1,
                    title: 'Delivery address',
                    active: _step == 1,
                    done: _step > 1,
                    onChange: _processing ? null : () => _goToStep(1),
                    summary: _step > 1 && address != null
                        ? '${address.fullName} — ${address.houseNumber}, ${address.city} - ${address.pincode}'
                        : null,
                    child: _addressStep(addresses, address),
                  ),
                  const SizedBox(height: 12),

                  // ── Step 2: review items ──
                  StepCard(
                    key: _stepKeys[1],
                    number: 2,
                    title: 'Review items',
                    active: _step == 2,
                    done: _step > 2,
                    onChange: _processing ? null : () => _goToStep(2),
                    summary: _step != 2
                        ? '${totals.itemCount} ${totals.itemCount == 1 ? 'item' : 'items'} · Delivery by $_deliveryLabel'
                        : null,
                    child: _reviewStep(totals),
                  ),
                  const SizedBox(height: 12),

                  // ── Step 3: payment ──
                  StepCard(
                    key: _stepKeys[2],
                    number: 3,
                    title: 'Payment',
                    active: _step == 3,
                    done: false,
                    summary: _step == 3 ? 'Choose how you want to pay' : null,
                    headerExtra: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 14, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text('Encrypted', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                        const SizedBox(width: 6),
                      ],
                    ),
                    child: _paymentStep(checkout, totals, hasPending),
                  ),
                  const SizedBox(height: 16),

                  // ── Order summary (website sidebar) ──
                  PriceDetailsCard(
                    itemCount: totals.itemCount,
                    subTotal: totals.subTotal,
                    discount: totals.discount,
                    tax: totals.tax,
                    total: totals.total,
                    children: [
                      if (address != null) ...[
                        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
                        Row(
                          children: [
                            const Icon(Icons.place_outlined, size: 15),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text('Delivering to ${address.fullName}',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${address.houseNumber}, ${address.street}, ${address.city} - ${address.pincode}',
                          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  CouponCard(
                    applied: _coupon,
                    enabled: !_processing,
                    onApply: (code) => _applyCoupon(code, totals.subTotal),
                    onRemove: _removeCoupon,
                  ),
                  const SizedBox(height: 12),
                  const TrustBadges(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step bodies ────────────────────────────────────────────────────────

  Widget _addressStep(AddressProvider provider, SavedAddress? selected) {
    final list = provider.addresses;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (provider.loading && list.isEmpty)
          const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator()),
        if (list.isEmpty && !_showForm && !provider.loading)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('You have no saved addresses yet.', style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
        if (list.isNotEmpty)
          RadioGroup<String>(
            groupValue: selected?.id,
            onChanged: (id) => setState(() => _selectedAddressId = id),
            child: Column(
              children: [
                for (final a in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AddressTile(
                      address: a,
                      selected: a.id == selected?.id,
                      deliveryLabel: _deliveryLabel,
                      onSelect: () => setState(() => _selectedAddressId = a.id),
                      onDeliverHere: () => _goToStep(2),
                    ),
                  ),
              ],
            ),
          ),
        if (!_showForm)
          OutlinedButton.icon(
            onPressed: () => setState(() => _showForm = true),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add a new delivery address'),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(14),
            ),
            child: AddressForm(
              initialName: _auth.profile?.name ?? _auth.name ?? '',
              initialPhone: _auth.profile?.mobileno ?? '',
              onCancel: list.isEmpty ? null : () => setState(() => _showForm = false),
              onSaved: (a) {
                setState(() {
                  _selectedAddressId = a.id;
                  _showForm = false;
                });
                _snack('Address saved successfully!');
                _goToStep(2);
              },
            ),
          ),
      ],
    );
  }

  Widget _reviewStep(_Totals totals) {
    final scheme = Theme.of(context).colorScheme;
    final green = Tone.green.foreground(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, l) in totals.lines.indexed) ...[
          if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 60,
                  height: 60,
                  color: Colors.white,
                  padding: const EdgeInsets.all(4),
                  child: NetImage(l.item.productImage, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.item.productName ?? 'Product',
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      'Qty ${l.quantity}${l.quantity > 1 ? ' · ${formatPrice(l.price)} each' : ''}',
                      style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                    ),
                    Text('Free delivery by $_deliveryLabel', style: TextStyle(fontSize: 12, color: green)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(formatPrice(l.lineTotal), style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(Icons.verified_user_outlined, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Order confirmation will be sent to your registered account.',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _goToStep(3),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('Continue to payment'),
        ),
      ],
    );
  }

  Widget _paymentStep(CheckoutProvider checkout, _Totals totals, bool hasPending) {
    final scheme = Theme.of(context).colorScheme;
    final isCod = _pay == PayOption.cod;
    final pendingOrder = checkout.order;
    final processingLabel = isCod
        ? 'Placing your order...'
        : (checkout.stage == CheckoutStage.idle ? 'Processing...' : checkout.stage.label);
    final buttonLabel = isCod
        ? 'Confirm order'
        : hasPending
            ? 'Retry payment of ${formatPrice(checkout.payment?.totalAmount ?? totals.total)}'
            : 'Pay ${formatPrice(totals.total)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioGroup<PayOption>(
          groupValue: _pay,
          onChanged: (v) {
            if (!_processing && v != null) setState(() => _pay = v);
          },
          child: Column(
            children: [
              for (final option in PayOption.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PayOptionTile(
                    option: option,
                    selected: _pay == option,
                    enabled: !_processing,
                    onSelect: () => setState(() => _pay = option),
                    codContent: option == PayOption.cod ? _codCaptcha() : null,
                  ),
                ),
            ],
          ),
        ),
        if (hasPending && !_processing && pendingOrder != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Tone.yellow.background(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.brandYellow.withValues(alpha: 0.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, size: 18, color: Tone.yellow.foreground(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(fontSize: 12.5, color: Tone.yellow.foreground(context)),
                      children: [
                        const TextSpan(text: 'Order '),
                        TextSpan(
                          text: '#${pendingOrder.displayNumber}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const TextSpan(
                          text: ' is waiting for payment. Click retry to complete it, no new order will be created.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.brandYellow,
            foregroundColor: Colors.black,
            disabledBackgroundColor: AppColors.brandYellow.withValues(alpha: 0.6),
            disabledForegroundColor: Colors.black87,
            minimumSize: const Size.fromHeight(54),
          ),
          onPressed: _processing ? null : _placeOrder,
          child: _processing
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black),
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: Text(processingLabel, overflow: TextOverflow.ellipsis)),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text(buttonLabel, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
        ),
        if (!isCod) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.lock_outline_rounded, size: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'Payments are processed securely by Razorpay. We never see or store your card details.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Cash on Delivery confirmation code (website "captcha").
  Widget _codCaptcha() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pay cash or UPI to the delivery partner on arrival. To confirm your order, enter the code shown below.',
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(8)),
              child: Text(
                _captcha,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 4),
              ),
            ),
            IconButton(
              tooltip: 'Refresh code',
              onPressed: _processing ? null : _refreshCaptcha,
              icon: const Icon(Icons.refresh_rounded),
            ),
            Expanded(
              child: TextField(
                controller: _captchaInput,
                enabled: !_processing,
                maxLength: 3,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: 'Enter code',
                  counterText: '',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AddressTile extends StatelessWidget {
  const _AddressTile({
    required this.address,
    required this.selected,
    required this.deliveryLabel,
    required this.onSelect,
    required this.onDeliverHere,
  });

  final SavedAddress address;
  final bool selected;
  final String deliveryLabel;
  final VoidCallback onSelect;
  final VoidCallback onDeliverHere;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final green = Tone.green.foreground(context);
    return Material(
      color: selected ? Tone.yellow.background(context).withValues(alpha: 0.5) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppColors.brandYellow : scheme.outlineVariant, width: selected ? 1.4 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Radio<String>(value: address.id),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(address.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          TonePill(label: address.typeLabel.toUpperCase(), small: true),
                          if (address.isDefault) const TonePill(label: 'Default', tone: Tone.yellow, small: true),
                          Text(address.phoneNumber, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant, height: 1.35),
                          children: [
                            TextSpan(
                              text: '${address.houseNumber}, ${address.street}, ${address.city}, ${address.state} - ',
                            ),
                            TextSpan(
                              text: address.pincode,
                              style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSurface),
                            ),
                          ],
                        ),
                      ),
                      if (address.landmark.isNotEmpty)
                        Text('Landmark: ${address.landmark}',
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      if (selected) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                backgroundColor: AppColors.brandYellow,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: onDeliverHere,
                              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                              label: const Text('Deliver here'),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.local_shipping_outlined, size: 15, color: green),
                                const SizedBox(width: 4),
                                Text('Delivery by $deliveryLabel',
                                    style: TextStyle(fontSize: 12, color: green, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayOptionTile extends StatelessWidget {
  const _PayOptionTile({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onSelect,
    this.codContent,
  });

  final PayOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelect;
  final Widget? codContent;

  IconData get _icon => switch (option) {
        PayOption.upi => Icons.smartphone_rounded,
        PayOption.card => Icons.credit_card_rounded,
        PayOption.netbanking => Icons.account_balance_outlined,
        PayOption.wallet => Icons.account_balance_wallet_outlined,
        PayOption.cod => Icons.payments_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget? trailing;
    if (option == PayOption.card) {
      trailing = Wrap(
        spacing: 4,
        children: [
          for (final brand in const ['VISA', 'MasterCard', 'RuPay'])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(brand, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800)),
            ),
        ],
      );
    } else if (option == PayOption.cod) {
      trailing = const TonePill(label: 'Pay at doorstep', tone: Tone.green, small: true);
    }

    return Material(
      color: selected ? Tone.yellow.background(context).withValues(alpha: 0.5) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppColors.brandYellow : scheme.outlineVariant, width: selected ? 1.4 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onSelect : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Radio<PayOption>(value: option, enabled: enabled),
                  Icon(_icon, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(option.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 6), trailing],
                ],
              ),
              if (selected && option.isOnline)
                Padding(
                  padding: const EdgeInsets.fromLTRB(48, 0, 0, 8),
                  child: Text(
                    "You'll enter your payment details securely in the Razorpay window after clicking Pay.",
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ),
              if (selected && codContent != null)
                Padding(padding: const EdgeInsets.fromLTRB(48, 0, 0, 10), child: codContent),
            ],
          ),
        ),
      ),
    );
  }
}
