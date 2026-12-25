/// Every backend route the app calls.
///
/// These are the same routes the Next.js website calls from
/// `src/redux-store/**/action.js`. All of them go to the API Gateway
/// (port 8085), which forwards them to the right microservice:
///
///   /auth/**      → AUTH-SERVICE
///   /products/**  → PRODUCTS-SERVICE  (port 8081)
///   /cart/**      → CART-SERVICE      (port 8083)
///   /order/**     → CART-SERVICE      (OrderService package)
///   /payment/**   → CART-SERVICE      (PaymentService package, Razorpay)
///
/// (routes defined in backend/ApiGateway/.../CorsGlobalConfig.java)
class ApiEndpoints {
  ApiEndpoints._();

  // ── AuthService ────────────────────────────────────────────────────────
  /// POST {email, password} → {token, message}
  static const login = '/auth/login';

  /// POST {name, mobileno, email, password} → 201 {token:"", message}
  static const signup = '/auth/signup';

  /// GET (Bearer) → {name, mobileno, email, role}
  static const profile = '/auth/profile';

  // ── ProductService ─────────────────────────────────────────────────────
  /// GET ?pageno&pagesize → `Page<ProductsDto>` (Spring)
  static const productsPage = '/products/page';

  /// GET ?category&pageno&pagesize → `Page<ProductsDto>`
  static const productsByCategory = '/products/page/category/main';

  /// GET ?query&pageno&pagesize → `Page<ProductsDto>`
  static const productsByQuery = '/products/page/query/main';

  /// GET ?q → search suggestions (website SearchBar)
  static const suggestions = '/products/suggestions';

  /// GET → `List<CategoryNode>` ({id, name, children})
  static const categoryTree = '/products/category/tree';

  /// GET → full Product document
  static String productById(String id) => '/products/$id';

  // ── CartService (all need "Authorization: Bearer <token>") ─────────────
  /// GET → Cart{id, userId, items[], summary{}}
  static const cart = '/cart';

  /// POST {productId, quantity, productName, productImage, price} → Cart
  static const cartAddItem = '/cart/item/add';

  /// PUT {productId, quantity} → Cart
  static const cartItem = '/cart/item';

  /// DELETE → Cart
  static String cartRemoveItem(String productId) => '/cart/item/$productId';

  /// DELETE → Cart
  static const cartClear = '/cart/clear';

  /// GET → int
  static const cartCount = '/cart/count';

  // ── Orders (CartService OrderController, all need the Bearer token) ────
  // Website: src/redux-store/Order/action.js + checkout/action.js
  /// POST CreateOrderRequestDTO → OrderResponseDTO (status PLACED, payment PENDING)
  static const orders = '/order';

  /// GET → `List<OrderResponseDTO>` of the logged-in user, newest first
  static const myOrders = '/order/user';

  /// GET → OrderResponseDTO
  static String orderById(String id) => '/order/$id';

  /// POST ?remarks= (no body) → OrderResponseDTO with status CANCELLED
  static String cancelOrder(String id) => '/order/$id/cancel';

  // ── Payments (CartService PaymentController + Razorpay) ────────────────
  /// POST {orderId, paymentMethod, currency:"INR"} → PaymentResponseDTO
  /// (gatewayOrderId = Razorpay order id, razorpayKeyId = public key)
  static const paymentInitiate = '/payment/initiate';

  /// POST {orderId, razorpayOrderId, razorpayPaymentId, razorpaySignature,
  /// paymentMethod} → PaymentResponseDTO. On success the backend marks the
  /// payment SUCCESS, confirms the order and removes the items from the cart.
  static const paymentVerify = '/payment/verify';

  /// GET → {paymentStatus, …}; re-checks Razorpay while the payment is pending
  static String paymentPoll(String orderId) => '/payment/poll/$orderId';
}
