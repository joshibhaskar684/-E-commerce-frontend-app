# 🛍️ Quick — Flutter E-commerce App

The Android app for **Quick** (quicksin.in). It uses **the same backend and the same APIs** as the
Next.js website (`frontend/website/E-commerece-frontend`), so a user can log in, browse, and use
the same cart on both.

This README covers everything needed to set it up and run it **on a real Android phone over USB**
(no emulator), including how each request travels from the phone to the backend on your PC.

---

## 📑 Contents

1. [Features](#-features)
2. [Tech stack](#-tech-stack)
3. [Project structure](#-project-structure)
4. [How a request travels: phone → USB → PC → backend](#-how-a-request-travels-phone--usb--pc--backend)
5. [One-time setup (tools)](#-one-time-setup-tools)
6. [One-time setup (phone)](#-one-time-setup-phone)
7. [Start the backend](#-start-the-backend)
8. [Run the app on the phone (step by step)](#-run-the-app-on-the-phone-step-by-step)
9. [Orders & payments (Razorpay) setup](#-orders--payments-razorpay-setup)
10. [Test every feature on the phone (checklist)](#-test-every-feature-on-the-phone-checklist)
11. [Alternative: connect over Wi-Fi instead of USB](#-alternative-connect-over-wi-fi-instead-of-usb)
12. [Where to configure what](#-where-to-configure-what)
13. [API reference (same as the website)](#-api-reference-same-as-the-website)
14. [Build a release APK](#-build-a-release-apk)
15. [Troubleshooting](#-troubleshooting)
16. [Known backend gaps](#-known-backend-gaps)
17. [Command cheat-sheet](#-command-cheat-sheet)

---

## ✨ Features

| Area | What the app does | Backend call |
|---|---|---|
| **Home** | Brand header + search, auto-playing banners, category shortcuts, "Top in Electronics" / "Trending in Fashion" rows, infinite "Explore all products" grid, AI promo | `GET /products/page`, `GET /products/page/category/main` |
| **Categories** | Category tree with a left rail and sub-category chips; falls back to the website's featured categories if the tree is empty | `GET /products/category/tree` |
| **Search** | Live suggestions (400 ms debounce like the website), recent searches, popular searches | `GET /products/suggestions`, `GET /products/page/query/main` |
| **Product list** | Promo strip, category chips (All, Clothing, Footwear, …), 2-column grid, infinite scroll, pull-to-refresh, sort (Relevance / Price: Low to High / Price: High to Low / Biggest Discount), **Filters sheet** (category tree from the backend + brands of the loaded products, *Clear all* / *Apply*), "N products" count, skeleton loaders | `/products/page*`, `GET /products/category/tree` |
| **Product details** | Swipeable gallery with pinch-zoom, price & discount, "Only N left in stock", **Add to cart → "Added to your cart" sheet**, **in-cart − / + stepper** (stops at stock), "2 in your cart · 5 items total" notice, Buy now, delivery & services, coupons for this order, colour, seller, description, specifications, ratings with **All reviews / Rate product** | `GET /products/{id}`, `POST /cart/item/add`, `PUT /cart/item`, `DELETE /cart/item/{id}` |
| **Cart** | Units count, − / + that update instantly and save after 0.6 s ("Saving..."), stock limit per product ("Only N in stock"), remove, clear cart, order summary (price, discount, delivery, taxes & GST, total, "You will save ₹X"), trust badges | `GET /cart`, `PUT /cart/item`, `DELETE /cart/item/{id}`, `DELETE /cart/clear`, `GET /products/{id}` (stock) |
| **Checkout** | 3 steps like the website: **1. Delivery address** (saved addresses + addresses from past orders, add new, Home/Work, default), **2. Review items**, **3. Payment** (UPI / Card / Net banking / Wallet through the **Razorpay checkout inside the app**, or **Cash on Delivery** with a captcha), coupons (QUICK50, WELCOME10, FREESHIP), retry a pending payment, order success page | `POST /order`, `POST /payment/initiate`, `POST /payment/verify`, `GET /payment/poll/{orderId}`, `POST /order/{id}/cancel` |
| **My Orders** | Search (product name or order ID), status chips (All / On the way / Delivered / Cancelled), time filter, order cards with Invoice, Track package, Cancel order (with reason), Buy again, Rate & review | `GET /order/user`, `POST /order/{id}/cancel` |
| **Order details** | Status, delivery progress timeline (Ordered → Confirmed → Shipped → Out for Delivery → Delivered), items, price details, delivery address, payment, invoice (copy to clipboard), cancel, rate your experience, need help | `GET /order/{id}` |
| **Reviews** | Rating summary with star filter bars, % recommend, aspect scores, customer photos with a viewer, search, "With Photos" / "Verified Buyers" filters, sort, helpful 👍/👎 votes, seller responses, **Write a Review** form (same sample reviews as the website) | – (in memory, like the website) |
| **Help & Policies** | All 9 website policies inside the app (privacy, terms, shipping, returns, refund, cancellation, cookies, payment & security, disclaimer) with links between them and an email/website contact block | – |
| **Auth** | Login and sign up with the website's validation rules; JWT kept in encrypted storage; auto-logout when the token expires | `POST /auth/login`, `POST /auth/signup` |
| **Account** | "Welcome back, Name", profile card, **Personal information** (full name, email, mobile or "Not provided"), **Shortcuts** (My Orders, My Cart, Wishlist, Help & Policies, Ask AI), theme (system/light/dark), **Server settings**, logout | `GET /auth/profile` |
| **Wishlist** | Heart on every product (asks you to log in first, like the website); wishlist page with prices, % off, "Saved 12 Dec", **Move to cart**, remove, summary (saved items, you save, total value); saved on the phone **per user** | – (local, like the website's `localStorage`) |
| **Ayira AI** | Streaming shopping-assistant chat (same AI endpoint as the website) | `POST https://ai.vhbuyio.in/api/chat` |
| **Look & feel** | Brand yellow `#FBBB02` + navy `#17283C` from the logo, Jost font (same as the website), dark mode, logo launcher icon and splash screen | – |

---

## 🧰 Tech stack

| Website (Next.js) | App (Flutter) | Why |
|---|---|---|
| `axios` | [`dio`](https://pub.dev/packages/dio) | HTTP client with interceptors |
| Redux Toolkit (actions + reducers) | [`provider`](https://pub.dev/packages/provider) (`ChangeNotifier`) | App state |
| `usertoken` cookie (`js-cookie`) | [`flutter_secure_storage`](https://pub.dev/packages/flutter_secure_storage) | Keeps the JWT encrypted (Android Keystore) |
| `localStorage` | [`shared_preferences`](https://pub.dev/packages/shared_preferences) | Server URL, theme, wishlist, recent searches, address |
| `<img>` | [`cached_network_image`](https://pub.dev/packages/cached_network_image) | Product images with disk cache |
| Jost font | [`google_fonts`](https://pub.dev/packages/google_fonts) | Same font as the website |
| Skeleton cards | [`shimmer`](https://pub.dev/packages/shimmer) | Loading placeholders |
| Razorpay `checkout.js` | [`razorpay_flutter`](https://pub.dev/packages/razorpay_flutter) | Razorpay's native checkout window (UPI apps, cards, net banking, wallets) inside the app |
| `<a href="mailto:…">` | [`url_launcher`](https://pub.dev/packages/url_launcher) | Opens the support email and website links on the policy pages |
| – | [`intl`](https://pub.dev/packages/intl) | ₹1,09,999 formatting |
| – | `flutter_launcher_icons`, `flutter_native_splash` (dev) | Generate icon + splash from the logo |

Versions installed on this PC: **Flutter 3.47.5 (stable) / Dart 3.13.4**, Android SDK 36, Android Studio JDK 21.

---

## 📂 Project structure

```
app/
├── lib/
│   ├── main.dart                     ← entry point: loads settings + saved login, then runApp()
│   ├── app.dart                      ← MaterialApp, themes, all Providers
│   ├── config/
│   │   ├── app_config.dart           ← ⚙️ BACKEND URL, AI URL, timeouts, page size   (edit me)
│   │   └── api_endpoints.dart        ← every backend path (/auth/login, /cart, …)
│   ├── core/
│   │   ├── network/api_client.dart   ← Dio client: base URL, Bearer token, logging, error messages
│   │   ├── network/api_exception.dart
│   │   ├── storage/token_storage.dart← JWT in secure storage ("usertoken")
│   │   ├── theme/app_colors.dart     ← 🎨 brand colours                              (edit me)
│   │   ├── theme/app_theme.dart      ← light/dark theme, font
│   │   └── utils/                    ← ₹ formatting, form validators, JWT decoding
│   ├── models/                       ← ProductSummary, ProductDetail, Cart, CategoryNode, Page, Profile
│   │   ├── order.dart                ←   Order, OrderItem, OrderAddress, status/payment labels
│   │   ├── payment.dart              ←   pay options, PaymentInfo, 🎟️ coupons (QUICK50 …) (edit me)
│   │   ├── address.dart              ←   SavedAddress + list of Indian states
│   │   ├── review.dart               ←   Review, ReviewStats, sort options
│   │   └── home_data.dart            ← 🏠 home banners, categories, popular searches (edit me)
│   ├── data/
│   │   ├── policies.dart             ← 📄 text of the 9 policy pages (copied from the website)
│   │   └── sample_reviews.dart       ←   the website's sample reviews
│   ├── services/                     ← one class per backend service (mirror of website redux actions)
│   │   ├── auth_service.dart         ←   LoginUser / RegisterUser / GetUser
│   │   ├── product_service.dart      ←   getProducts / …withCategory / …withQuery / details / tree
│   │   ├── cart_service.dart         ←   GET/POST/PUT/DELETE /cart…
│   │   ├── order_service.dart        ←   POST /order, GET /order/user, GET /order/{id}, cancel
│   │   ├── payment_service.dart      ←   POST /payment/initiate, /payment/verify, GET /payment/poll
│   │   ├── razorpay_checkout.dart    ←   opens the Razorpay window, returns success/failure
│   │   └── ai_chat_service.dart      ←   streaming AI chat (SSE)
│   ├── providers/                    ← app state (mirror of website reducers)
│   │   ├── auth_provider.dart        ←   login state, profile, logout
│   │   ├── cart_provider.dart        ←   cart, delayed quantity saves, stock limits
│   │   ├── checkout_provider.dart    ←   order + payment steps of the checkout
│   │   ├── orders_provider.dart      ←   My Orders list, details, cancel
│   │   ├── address_provider.dart     ←   saved addresses (per user, on the phone)
│   │   ├── wishlist_provider.dart    ←   wishlist (per user, on the phone)
│   │   ├── reviews_provider.dart     ←   reviews + helpful votes (in memory)
│   │   ├── settings_provider.dart    ←   server URL + theme (saved on phone)
│   │   ├── paged_products.dart       ←   infinite-scroll helper
│   │   └── shell_controller.dart     ←   bottom-tab switching
│   ├── screens/                      ← UI pages + routes.dart (all navigation)
│   │   ├── checkout/                 ←   checkout_screen (3 steps), address_form, order_success_screen
│   │   ├── account/                  ←   account, orders, order_details, wishlist, server settings
│   │   ├── reviews/reviews_screen.dart
│   │   ├── policies/policies_screen.dart ← policy list + one policy page
│   │   ├── products/                 ←   product list, product_filter_sheet (Filters), product details
│   │   └── …                         ←   home, categories, search, cart, auth, ai, shell
│   └── widgets/                      ← reusable UI (ProductCard, NetImage, PriceRow, skeletons,
│                                         shop_widgets: promo strip, status pills, stars, trust badges)
├── assets/
│   ├── images/logo.jpg, logo_mark.png, logo_symbol.png   ← logo (from "shared image.jpg")
│   └── icon/app_icon*.png, splash*.png                   ← sources for launcher icon & splash
├── android/
│   └── app/
│       ├── build.gradle.kts          ← applicationId, minSdk, signing
│       ├── proguard-rules.pro        ← keeps Razorpay classes in release builds
│       └── src/main/
│           ├── AndroidManifest.xml   ← app name "Quick", INTERNET permission
│           └── res/xml/network_security_config.xml  ← allows http:// to your PC
├── test/
│   ├── widget_test.dart              ← unit tests (formatting, validators, models, JWT)
│   ├── shop_logic_test.dart          ← coupons, cart maths, orders, reviews, policies, filters
│   └── product_filter_sheet_test.dart ← opens the Filters sheet and taps through it
└── pubspec.yaml                      ← dependencies, assets, icon & splash config
```

**Website ↔ App mapping**

| Website file | App file |
|---|---|
| `.env` → `NEXT_PUBLIC_BACKEND_URL` | `lib/config/app_config.dart` → `defaultApiBaseUrl` |
| `src/redux-store/user/action.js` | `lib/services/auth_service.dart` + `lib/providers/auth_provider.dart` |
| `src/redux-store/products/action.js` | `lib/services/product_service.dart` |
| `src/redux-store/Categories/action.js` | `ProductService.getCategoryTree()` |
| `app/(public)/products/ProductsClient.jsx`, `components/Products/Sidebar/**` (sort + Filters) | `lib/screens/products/product_list_screen.dart` + `product_filter_sheet.dart` |
| `src/redux-store/cart/action.js` | `lib/services/cart_service.dart` + `lib/providers/cart_provider.dart` |
| `src/redux-store/checkout/action.js` | `lib/services/order_service.dart`, `payment_service.dart` + `lib/providers/checkout_provider.dart` |
| `app/(public)/(account)/account/checkout/page.jsx` | `lib/screens/checkout/checkout_screen.dart` (+ `address_form.dart`, `order_success_screen.dart`) |
| `src/redux-store/Order/action.js` | `lib/services/order_service.dart` + `lib/providers/orders_provider.dart` |
| `app/(public)/(account)/account/orders/page.jsx`, `orders/[orderId]/page.jsx` | `lib/screens/account/orders_screen.dart`, `order_details_screen.dart`, `order_widgets.dart` |
| `src/redux-store/address/action.js` | `lib/providers/address_provider.dart` |
| `src/redux-store/wishList/action.js`, `account/wishlist/page.jsx` | `lib/providers/wishlist_provider.dart`, `lib/screens/account/wishlist_screen.dart` |
| `components/Reviews/ReviewsComponent.jsx` (`/products/reviews`) | `lib/screens/reviews/reviews_screen.dart`, `lib/providers/reviews_provider.dart` |
| `app/(public)/policy/**` | `lib/data/policies.dart` + `lib/screens/policies/policies_screen.dart` |
| `account/profile/page.jsx` | `lib/screens/account/account_screen.dart` |
| `src/components/ModalAi/AiModal.jsx` | `lib/services/ai_chat_service.dart` + `lib/screens/ai/ai_chat_screen.dart` |
| `src/proxy.js` (protect `/account`) | `AppRoutes.ensureLoggedIn()` in `lib/screens/routes.dart` |
| `components/Home/...CategoryData.js`, `Carsoule.js` | `lib/models/home_data.dart` |

---

## 🔌 How a request travels: phone → USB → PC → backend

The backend runs on **your PC**. The app runs on **your phone**. On the phone, `localhost` means
*the phone itself*, not your PC. So we need a tunnel.
**`adb reverse`** creates that tunnel **through the USB cable**.

```
 ┌─────────────────────────── ANDROID PHONE ───────────────────────────┐
 │  Quick app                                                          │
 │   Screen (e.g. ProductListScreen)                                   │
 │     → Provider / Service  (ProductService.getProducts)              │
 │     → ApiClient (Dio)                                               │
 │         GET http://localhost:8085/products/page?pageno=0&pagesize=12│
 │         Authorization: Bearer <JWT>        (only when logged in)    │
 │                           │                                         │
 │   phone's localhost:8085  ◄── opened by `adb reverse`, owned by adbd│
 └───────────────────────────┼─────────────────────────────────────────┘
                             │  USB cable (ADB protocol)
 ┌───────────────────────────┼──────────────── WINDOWS PC ─────────────┐
 │   adb server  ──────────► PC's localhost:8085                       │
 │                              │                                      │
 │                   Spring Cloud API Gateway  (port 8085)             │
 │                   routes by path (CorsGlobalConfig.java):           │
 │                     /auth/**     → lb://AUTH-SERVICE      (8080)    │
 │                     /products/** → lb://PRODUCTS-SERVICE  (8081)    │
 │                     /cart/**     → lb://CART-SERVICE      (8083)    │
 │                     /order/**, /payment/** → CART-SERVICE (see ⚠️)  │
 │                              │  asks Eureka (8761) where it runs    │
 │                              ▼                                      │
 │                   Microservice → MySQL / MongoDB / Kafka            │
 │                              │                                      │
 │   JSON response ◄────────────┘ back through Gateway → adb → USB     │
 └─────────────────────────────────────────────────────────────────────┘
```

Step by step:

1. **The app builds the URL.** `ApiClient` joins the base URL (`http://localhost:8085` by default,
   see [Where to configure what](#-where-to-configure-what)) with the path from `api_endpoints.dart`.
2. **The token is attached.** If you are logged in, `ApiClient` adds
   `Authorization: Bearer <token>` (the token from `POST /auth/login`). The website sends the same
   header, reading the token from its `usertoken` cookie instead.
3. **The phone's `localhost:8085` is a tunnel.** After you run `adb reverse tcp:8085 tcp:8085`,
   the ADB daemon on the phone (`adbd`) listens on the phone's port 8085. Every connection to it
   is carried over the USB cable to the adb server on the PC, which opens a connection to the
   PC's `localhost:8085`. No Wi-Fi, no IP addresses and no firewall rules are involved.
4. **The Gateway routes it.** The Spring Cloud Gateway (port 8085) matches the path (`/products/**`),
   asks Eureka (8761) where `PRODUCTS-SERVICE` is running (`127.0.0.1:8081`), and forwards the
   request with the same headers.
5. **The microservice answers.** For example, ProductService reads MongoDB and returns a Spring
   `Page` JSON. CartService and AuthService verify the JWT (RS256 public key) on protected routes.
6. **The response goes back** the same way: Gateway → adb server → USB → phone → Dio → the model
   classes (`ProductSummary.fromJson` …) → Provider → the screen rebuilds.

You can **watch this live**: when you run `flutter run`, every request is printed in the terminal:

```
[API] → GET http://localhost:8085/products/page?pageno=0&pagesize=12
[API] ← 200 GET http://localhost:8085/products/page?pageno=0&pagesize=12 84ms
[API] → GET http://localhost:8085/cart  (with Bearer token)
[API] ← 200 GET http://localhost:8085/cart 41ms
```

Things that matter for the website but **not** for the app:

* **CORS**: the Gateway only allows `http://localhost:3000`. CORS is enforced by browsers only;
  a native app is not a browser, so the app doesn't need a CORS change.
* **Cookies**: `/auth/login` sets a `usertoken` cookie (`Secure; SameSite=None`) for the website.
  The same response also returns `{ "token": "…" }` in the body; the app stores that token
  in encrypted storage and sends it as a header.
* **Plain HTTP**: Android 9+ blocks `http://` by default. The app allows it through
  `android/app/src/main/res/xml/network_security_config.xml` so it can reach your PC.

---

## 🛠️ One-time setup (tools)

> ✅ Already done on this PC (Sept 2026). Repeat these steps on a teammate's PC.

### 1. Flutter SDK
Installed at **`C:\Users\joshi\develop\flutter`** (Flutter 3.47.5 stable). Flutter must be in a
path **without spaces**.

On a new PC:
1. Download the Windows zip from <https://docs.flutter.dev/install/archive> (stable channel).
2. Extract to e.g. `C:\Users\<you>\develop\flutter`.
3. Add `C:\Users\<you>\develop\flutter\bin` to the **user** `Path`
   (Start → "Edit environment variables for your account" → Path → New).
   *(This was already added on this PC. Open a **new** terminal so it takes effect.)*
4. Check:
   ```bash
   flutter --version
   ```

### 2. Android Studio + Android SDK
Already installed: Android Studio, SDK at `C:\Users\joshi\AppData\Local\Android\Sdk`
(platform android-36, build-tools 35/36, platform-tools = `adb`). Flutter uses the JDK bundled
with Android Studio (`C:\Program Files\Android\Android Studio\jbr`, Java 21).

On a new PC: install Android Studio → open **More Actions → SDK Manager** and install
*Android SDK Platform (latest)*, *Android SDK Build-Tools*, *Android SDK Platform-Tools* and
*Android SDK Command-line Tools (latest)*.

### 3. Accept the Android SDK licenses (do this yourself once)
`flutter doctor` currently says *"Some Android licenses not accepted"*. Read and accept them with:
```bash
flutter doctor --android-licenses
```
Press `y` for each license. (The main SDK license is already accepted, so builds work, but
accepting the rest avoids surprises when Gradle downloads new components.)

### 4. Git
Flutter needs Git (already installed: `C:\Program Files\Git`).

### 5. Check everything
```bash
flutter doctor -v
```
You need ✓ for **Flutter** and **Android toolchain**. The *Visual Studio* warning only matters for
Windows desktop apps and can be ignored.

### 6. Editor (optional)
VS Code with the **Flutter** extension, or Android Studio with the **Flutter** plugin.
Open the folder `frontend/Apps/app`.

---

## 📱 One-time setup (phone)

1. **Enable Developer options**: *Settings → About phone →* tap **Build number** 7 times
   (on Xiaomi/Redmi/POCO: *MIUI/HyperOS version*; on Samsung: *Software information → Build number*).
2. **Enable USB debugging**: *Settings → System → Developer options → USB debugging* = ON.
   - Xiaomi/Redmi/POCO: also turn on **Install via USB** and **USB debugging (Security settings)**
     (needs a SIM + Mi account sign-in).
   - Oppo/Realme/Vivo: also turn on **Disable permission monitoring** if the install is blocked.
3. Connect the phone with a **data** USB cable (some cheap cables only charge).
4. On the phone, pick USB mode **File transfer / MTP** if asked.
5. Accept the **"Allow USB debugging?"** prompt (tick *Always allow from this computer*).
6. Check that the PC sees it:
   ```bash
   adb devices
   ```
   You should see `XXXXXXXX    device`. If it says `unauthorized`, unlock the phone and accept
   the prompt. If nothing shows up, see [Troubleshooting](#-troubleshooting).
   ```bash
   flutter devices
   ```
   should list your phone (e.g. `Redmi Note 12 (mobile) • XXXXXXXX • android-arm64`).

---

## 🖥️ Start the backend

The app needs the same backend as the website (folder `Sem 6 Project/backend`). Start the services
**in this order** (from IntelliJ, or `mvnw spring-boot:run` in each project folder):

| # | Service | Folder | Port | Needs |
|---|---|---|---|---|
| 0 | Kafka / Redis / Elasticsearch | `backend/AuthService/service/docker-compose.yml` → `docker compose up -d` | 9092 / 6379 / 9200 | Docker Desktop |
| 1 | **Eureka** (service registry) | `backend/ServiceDiscover/registry.discoveryserver` | **8761** | – |
| 2 | **AuthService** | `backend/AuthService/service` | 8080 | MySQL + env vars `JDBC_DB_URL`, `JDBC_DB_USERNAME`, `JDBC_DB_PASSWORD`, `JWT_SECRET_KEY`, `RS256_PUBLIC_KEY`, `RS256_PRIVATE_KEY`, `MAIL_*`, `RAZORPAY_*`, `GOOGLE_CLIENT_*`, `FRONTEND_URL`, `FRONTEND_REDIRECT_URL` |
| 3 | **ProductService** | `backend/ProductService/ProductServiceApp` | 8081 | `MANGO_DB_URI`, `RS256_PUBLIC_KEY`, `KAFKA_SERVER_PORT` (e.g. `localhost:9092`) |
| 4 | **CartService** | `backend/CartService/CartServiceApp` | 8083 | `MANGO_DB_URI`, `RS256_PUBLIC_KEY`, `KAFKA_SERVER_PORT` |
| 5 | **API Gateway** | `backend/ApiGateway/v2/gateway` | **8085** | – |

Check that it works **on the PC** before touching the phone:

1. Open <http://localhost:8761>. `AUTH-SERVICE`, `PRODUCTS-SERVICE`, `CART-SERVICE` and
   `APIGATEWAY` must be listed (it can take ~30 s after start-up).
2. Call the gateway:
   ```bash
   curl "http://localhost:8085/products/page?pageno=0&pagesize=1"
   ```
   You should get JSON with `"content": [...]`. If this fails on the PC, it will fail on the phone too.

---

## ▶️ Run the app on the phone (step by step)

Open a **new** terminal (PowerShell, cmd or the VS Code terminal) and:

**1. Go to the project**
```bash
cd "C:\Users\joshi\OneDrive\Desktop\Sem 6 Project\frontend\Apps\app"
```

**2. Download the Dart packages** (first time, and after changing `pubspec.yaml`)
```bash
flutter pub get
```

**3. Check the phone is connected**
```bash
adb devices
```

**4. Create the USB tunnel for the backend port** (repeat after every re-plug or phone reboot)
```bash
adb reverse tcp:8085 tcp:8085
```
Check it:
```bash
adb reverse --list
```
→ a line ending in `tcp:8085 tcp:8085` (e.g. `UsbFfs tcp:8085 tcp:8085`)

**5. Run the app**
```bash
flutter run
```
The first build takes a few minutes (Gradle downloads its dependencies); later builds are much
faster. The app installs and opens on the phone. In the terminal:

| Key | Action |
|---|---|
| `r` | Hot reload (apply code changes instantly, keeps state) |
| `R` | Hot restart (restart the app) |
| `q` | Quit |

If more than one device is connected, pick one with `flutter run -d <device-id>`
(IDs come from `flutter devices`).

**6. Try it**
- Home loads products → the phone reaches the gateway ✅
- **Account → Server settings → Test** shows *"Connected to http://localhost:8085 in XX ms"*.
- Sign up, log in, open a product, add to cart.

> If you see **"Cannot reach the server at http://localhost:8085"**, either the backend isn't
> running or the `adb reverse` tunnel is gone. Run step 4 again and pull down to refresh.

---

## 💳 Orders & payments (Razorpay) setup

Orders and payments live **inside CartService** (`backend/CartService/CartServiceApp`, packages
`OrderService` and `PaymentService`). The app calls them exactly like the website's
`redux-store/checkout/action.js` and `redux-store/Order/action.js`.

### 1. Add the gateway routes (one time, ⚠️ needed by the website too)

The API Gateway currently forwards only `/auth/**`, `/products/**` and `/cart/**`. Without two more
routes, **My Orders**, **Checkout** and **Order details** get `404` through port 8085.

Open `backend/ApiGateway/v2/gateway/src/main/java/ApiGateway/Configuration/CorsGlobalConfig.java`
and add these two routes next to the `cart-service` route:

```java
                .route("order-service", r -> r.path("/order/**")
                        .uri("lb://CART-SERVICE"))
                .route("payment-service", r -> r.path("/payment/**")
                        .uri("lb://CART-SERVICE"))
```

Restart the gateway, then check it **on the PC** (use a real token from `POST /auth/login`):

```powershell
curl.exe -H "Authorization: Bearer <your token>" http://localhost:8085/order/user
```

`[]` or a JSON list means the route works. `404` means the gateway wasn't restarted.

### 2. Give CartService your Razorpay **test** keys

1. Log in to the Razorpay Dashboard and switch to **Test mode** (toggle at the top).
2. *Account & Settings → API Keys → Generate Test Key*. You get a **Key Id** (`rzp_test_…`) and a
   **Key Secret**.
3. Set them as environment variables for CartService (IntelliJ: *Run → Edit Configurations →
   CartServiceApp → Environment variables*), next to `MANGO_DB_URI`, `RS256_PUBLIC_KEY`, `KAFKA_SERVER_PORT`:

   | Variable | Value | Needed? |
   |---|---|---|
   | `RAZORPAY_KEY_ID` | `rzp_test_…` | ✅ yes |
   | `RAZORPAY_KEY_SECRET` | the test secret | ✅ yes (CartService checks the payment signature with it) |
   | `RAZORPAY_WEBHOOK_SECRET` | any value | optional — Razorpay's servers can't reach `localhost`, so the app confirms payments with `/payment/verify` and `/payment/poll` instead |

4. Restart CartService.

> 🔒 The **Key Secret stays on the backend**. The app never contains a Razorpay key: it receives
> the public Key Id from `POST /payment/initiate` for each payment.

### 3. What happens when you tap "Pay ₹X" (online payment)

```
 App (checkout_screen.dart)               CartService (via gateway :8085)            Razorpay
 ─────────────────────────                ──────────────────────────────             ────────
 1. POST /order  {address, items, PREPAID} ─► creates the order (PLACED, payment PENDING)
 2. POST /payment/initiate {orderId, UPI…} ─► creates a Razorpay order ───────────────► order_…
                                          ◄── {gatewayOrderId, razorpayKeyId, amount}
 3. razorpay_flutter opens the checkout window (UPI apps / card / net banking / wallet) ──►
                                          ◄────────────── payment id + signature ──────────────
 4. POST /payment/verify {orderId, razorpayOrderId, razorpayPaymentId, razorpaySignature}
                                          ─► checks the signature with RAZORPAY_KEY_SECRET
                                          ◄── SUCCESS → order CONFIRMED, cart items removed
 5. If step 4 is unclear: GET /payment/poll/{orderId} (5 tries, every 3 s)
 6. "Payment successful!" page → View order details / Continue shopping
```

* **Cash on Delivery:** only step 1 (with `COD`), then the app empties the cart, same as the website.
  You must type the 3-digit captcha first.
* **You close the Razorpay window:** the order stays *Payment pending*. The checkout button
  changes to **Retry payment of ₹X**, which reuses the same order (no duplicate order). If you
  change the address, the items, the coupon, or switch between online payment and Cash on
  Delivery, the old unpaid order is cancelled with the remark "Replaced by an updated checkout"
  and a new one is created (website behaviour).

### 4. Test payments on the phone (no real money)

With **test keys**, the Razorpay window shows a *Test mode* banner and no money moves:

* **UPI:** enter `success@razorpay` (payment succeeds) or `failure@razorpay` (payment fails).
* **Cards / net banking / wallets:** use the test card numbers from the Razorpay docs page
  *"Test Card Details"*; for net banking and wallets the test bank page has **Success** and
  **Failure** buttons.

Then open **Account → My Orders**: the order shows *Payment successful* (or *Payment pending* /
*Payment failed*).

---

## 🧪 Test every feature on the phone (checklist)

Do this once after `adb reverse tcp:8085 tcp:8085` and `flutter run`, with the backend running and
the gateway routes from the section above added.

| # | Where | Do this | You should see |
|---|---|---|---|
| 1 | Home → *View all* / Categories | Open a category, tap the **chips** (All, Clothing, Footwear, …), open **Sort**, then **Filters**: open a branch with **+**, tick a sub-category or a brand, **Apply** | List reloads per chip and per sub-category; a brand shows "Showing N of M products" and a removable *Brand* chip; sort labels like the website |
| 2 | Any product | Tap ♥ while **logged out** | "Please login first to save items to your wishlist" + **LOGIN** |
| 3 | Product page (logged in) | **Add to cart** | "Added to your cart" sheet with *Items in cart* and *This item subtotal* |
| 4 | Product page | Use **− IN CART +** | Quantity changes; "+" stops at the stock; green "N in your cart · M items total" bar |
| 5 | Product page | **All reviews**, then **Rate product** | Reviews page for that product; the *Write a Review* form opens |
| 6 | Cart tab | Tap **+** quickly a few times | Number changes at once, "Saving..." then saved; "Only N in stock" at the limit |
| 7 | Cart tab | **Proceed to checkout** | Step 1 *Delivery address* (form opens if you have no address yet) |
| 8 | Checkout | Add an address → **Save and deliver here** → **Continue to payment** → apply `QUICK50` | Steps tick off; coupon discount in the summary |
| 9 | Checkout → Payment | Choose **Cash on Delivery**, type the captcha, **Confirm order** | "Order placed!" page; cart is empty |
| 10 | Checkout → Payment | Choose **UPI**, **Pay ₹X**, use `success@razorpay` | Razorpay window → "Payment successful!" page |
| 11 | Account → My Orders | Search, status chips, time filter | Orders filter correctly |
| 12 | An order | **Track package**, **Invoice → Copy invoice**, **Cancel order** (pick a reason) | Timeline sheet; invoice copied; "Order #N cancelled successfully" |
| 13 | Account → Wishlist | **Move to cart**, remove | Item moves to the cart; summary updates |
| 14 | Account → Help & Policies | Open a policy, tap a link inside it, tap **Email** | Policy pages open in the app; the email app opens |

---

## 📶 Alternative: connect over Wi-Fi instead of USB

Use this if you want to unplug the phone after installing the app.

1. Connect the **phone and the PC to the same Wi-Fi** (hotspots with "client isolation", such as
   many college/office networks, block device-to-device traffic).
2. Find the PC's IP:
   ```bash
   ipconfig
   ```
   → *Wireless LAN adapter Wi-Fi → IPv4 Address*, e.g. `192.168.1.5`.
3. Allow port 8085 through Windows Firewall (run PowerShell **as Administrator**, once):
   ```bash
   netsh advfirewall firewall add rule name="Quick API Gateway 8085" dir=in action=allow protocol=TCP localport=8085
   ```
   Also make sure the Wi-Fi is set to a **Private** network profile.
4. Test from the **phone's browser**: `http://192.168.1.5:8085/products/page?pageno=0&pagesize=1`.
5. Point the app at it, either way:
   - **No rebuild:** in the app go to *Account → Server settings*, enter `http://192.168.1.5:8085`,
     tap **Test**, then **Save**.
   - **At build time:**
     ```bash
     flutter run --dart-define=API_BASE_URL=http://192.168.1.5:8085
     ```

Spring Boot listens on all network interfaces (`0.0.0.0`) by default, so the gateway is reachable
at the PC's IP. Only the gateway port (8085) needs to be open; the gateway talks to the other
services on `127.0.0.1` inside the PC.

---

## ⚙️ Where to configure what

| What | Where | Notes |
|---|---|---|
| **Backend (API Gateway) URL (default)** | `lib/config/app_config.dart` → `defaultApiBaseUrl` | Default `http://localhost:8085` (works with `adb reverse`) |
| Backend URL at build time | `flutter run --dart-define=API_BASE_URL=http://IP:8085` | Overrides the default without editing code |
| Backend URL at runtime | App → **Account → Server settings** | Saved on the phone; takes priority over both above. "Reset to default" removes it |
| AI chat URL | `lib/config/app_config.dart` → `aiChatUrl` or `--dart-define=AI_CHAT_URL=…` | Same URL as the website AI modal |
| API paths (`/auth/login`, `/cart`, …) | `lib/config/api_endpoints.dart` | Change here if a backend route changes |
| Request timeouts | `lib/config/app_config.dart` → `connectTimeout`, `receiveTimeout` | |
| Products per page | `lib/config/app_config.dart` → `pageSize` | Website uses 12 |
| Website link (About, Razorpay logo) | `lib/config/app_config.dart` → `websiteUrl` | |
| **Razorpay keys** | **Backend** env vars `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET` on CartService | The app has no key; it gets the Key Id from `POST /payment/initiate` |
| Razorpay window (shop name, colour, logo) | `lib/screens/checkout/checkout_screen.dart` → `_razorpayOptions` | Same values as the website (`Quick`, `#2874f0`, `/QuickLogo.png`) |
| Payment options shown at checkout | `lib/models/payment.dart` → `enum PayOption` | Backend names: `UPI`, `CREDIT_CARD`, `NET_BANKING`, `WALLET`, `COD` |
| Coupons (`QUICK50`, `WELCOME10`, `FREESHIP`) | `lib/models/payment.dart` → `Coupons` | Same rules as the website checkout |
| Order status / payment labels, delivery estimate (3 days) | `lib/models/order.dart` → `OrderLabels` | |
| Cancel reasons | `lib/screens/account/order_widgets.dart` → `cancelReasons` | |
| Policy pages text, support email | `lib/data/policies.dart` | Copied from the website `app/(public)/policy/**` |
| Sample reviews | `lib/data/sample_reviews.dart` | Same 6 reviews as the website |
| Indian states in the address form | `lib/models/address.dart` → `indianStates` | |
| Release-build keep rules | `android/app/proguard-rules.pro` | Razorpay rules; Flutter adds this file automatically |
| Request logging (`[API] → …`) | `lib/core/network/api_client.dart` | Only printed in debug builds |
| Error messages shown to users | `lib/core/network/api_client.dart` → `_defaultMessage` | |
| Brand colours | `lib/core/theme/app_colors.dart` | Sampled from the logo |
| Theme (buttons, inputs, font) | `lib/core/theme/app_theme.dart` | Font: `GoogleFonts.jostTextTheme` |
| Home banners, category shortcuts, popular searches | `lib/models/home_data.dart` | Copied from the website data files |
| Home product rows (which categories) | `lib/screens/home/home_screen.dart` → `ProductRowSection(category: 'electronics')` | Value must match a product's `categoryPath` entry |
| Form rules (name ≥ 3, 10-digit mobile, …) | `lib/core/utils/validators.dart` | Same as website signup |
| App name on the phone | `android/app/src/main/AndroidManifest.xml` → `android:label="Quick"` | |
| Application ID / package | `android/app/build.gradle.kts` → `applicationId`, `namespace` (`com.quicksin.quick`) | Changing it also means moving `MainActivity.kt` |
| App version | `pubspec.yaml` → `version: 1.0.0+1` | `versionName+versionCode` |
| Min / target Android version | `android/app/build.gradle.kts` → `minSdk`, `targetSdk` | Defaults come from Flutter |
| Allow `http://` (cleartext) | `android/app/src/main/res/xml/network_security_config.xml` | Set to `false` once the API is on HTTPS |
| Internet permission | `android/app/src/main/AndroidManifest.xml` | Already added |
| Launcher icon | `assets/icon/app_icon.png`, `app_icon_foreground.png` + `flutter_launcher_icons:` in `pubspec.yaml` | Regenerate: `dart run flutter_launcher_icons` |
| Splash screen | `assets/icon/splash_*.png` + `flutter_native_splash:` in `pubspec.yaml` | Regenerate: `dart run flutter_native_splash:create` |
| Logo inside the app | `assets/images/logo_mark.png` (full), `logo_symbol.png` (bag) | Made from `Downloads/shared image.jpg` |
| Release signing key | `android/app/build.gradle.kts` → `buildTypes.release.signingConfig` | Uses the debug key for now |
| Backend port | `backend/ApiGateway/v2/gateway/src/main/resources/application.properties` → `server.port=8085` | If you change it, also change the `adb reverse` port and the app URL |

---

## 📡 API reference (same as the website)

All paths go to the API Gateway (`<baseUrl>` = `http://localhost:8085`). 🔒 = needs
`Authorization: Bearer <token>`; the app adds it automatically after login.

| Method & path | Auth | Request | Response | Used in |
|---|---|---|---|---|
| `POST /auth/login` | – | `{email, password}` | `{token, message}` (+ `usertoken` cookie for the web) | Login |
| `POST /auth/signup` | – | `{name, mobileno, email, password}` | `201 {token:"", message}` / `409` if the email exists | Sign up |
| `GET /auth/profile` | 🔒 | – | `{name, mobileno, email}` | Account |
| `GET /products/page?pageno&pagesize` | – | `pageno` is **0-based** (app sends page − 1, like the website) | Spring `Page<ProductsDto>` | Home, All products |
| `GET /products/page/category/main?category&pageno&pagesize` | – | `category` must be in the product's `categoryPath` | `Page<ProductsDto>` | Category lists, home rows |
| `GET /products/page/query/main?query&pageno&pagesize` | – | name contains `query` (case-insensitive) | `Page<ProductsDto>` | Search results |
| `GET /products/suggestions?q` | – | – | list of names/objects | Search suggestions |
| `GET /products/category/tree` | – | – | `[{id, name, children:[…]}]` | Categories tab, Filters sheet |
| `GET /products/{id}` | – | – | full `Product` document | Product details |
| `GET /cart` | 🔒 | – | `{id, userId, items:[…], summary:{subTotal, discount, deliveryFee, tax, totalAmount}}` | Cart |
| `POST /cart/item/add` | 🔒 | `{productId, quantity, productName, productImage, price}` | Cart | Add to cart / Buy now |
| `PUT /cart/item` | 🔒 | `{productId, quantity}` | Cart | Quantity stepper |
| `DELETE /cart/item/{productId}` | 🔒 | – | Cart | Remove item |
| `DELETE /cart/clear` | 🔒 | – | Cart | Clear cart |
| `POST /order` | 🔒 | `{paymentMethod, discountAmount, shippingCharge, taxAmount, addressSnapshot:{fullName, phoneNumber, houseNumber, street, landmark, city, state, country, pincode, addressType, …}, items:[{productId, productName, productImages, price, originalPrice, quantity, discountAmount, subtotal}]}` | `Order` (`id`, `orderNumber`, `orderStatus`, `paymentStatus`, …) | Checkout |
| `GET /order/user` | 🔒 | – | `[Order]` | My Orders, saved addresses |
| `GET /order/{orderId}` | 🔒 | – | `Order` with items + status history | Order details, after payment |
| `POST /order/{orderId}/cancel?remarks=…` | 🔒 | – | `Order` | Cancel order, replace an unpaid order |
| `POST /payment/initiate` | 🔒 | `{orderId, paymentMethod, currency:"INR"}` | `{gatewayOrderId, razorpayKeyId, totalAmount, currency, paymentStatus, …}` | Checkout (online) |
| `POST /payment/verify` | 🔒 | `{orderId, razorpayOrderId, razorpayPaymentId, razorpaySignature, paymentMethod}` | `{paymentStatus:"SUCCESS", …}` | After the Razorpay window |
| `GET /payment/poll/{orderId}` | 🔒 | – | `{paymentStatus}` | Waiting for confirmation |

> ⚠️ `/order/**` and `/payment/**` need the two gateway routes from
> [Orders & payments setup](#-orders--payments-razorpay-setup), step 1.
| `POST https://ai.vhbuyio.in/api/chat` | – | `{messages:[{role, content}]}`, `Accept: text/event-stream` | SSE `data: {"type":"delta","text":"…"}` | Ayira AI |

---

## 📦 Build a release APK

```bash
flutter build apk --release
```
The APK is at `build\app\outputs\flutter-apk\app-release.apk`. Install it on the connected phone with:
```bash
adb install -r build\app\outputs\flutter-apk\app-release.apk
```
A release build keeps the saved **Server settings** URL, so set it in the app (or build with
`--dart-define=API_BASE_URL=…`). It is signed with the debug key for now; create an upload
keystore before publishing to the Play Store (<https://docs.flutter.dev/deployment/android>).

Release builds shrink the code with R8. `android/app/proguard-rules.pro` keeps the Razorpay
classes; without it the Razorpay window can fail to open in a release APK (debug builds are not
affected).

---

## 🩺 Troubleshooting

| Problem | Fix |
|---|---|
| `flutter` is not recognized | Open a **new** terminal (PATH was updated), or add `C:\Users\joshi\develop\flutter\bin` to your user Path. |
| `adb devices` shows nothing | Use a data cable, try another USB port, set USB mode to *File transfer*, install the phone maker's USB driver (Samsung/Xiaomi) or the *Google USB Driver* (SDK Manager → SDK Tools). Then `adb kill-server` and `adb devices`. |
| `adb devices` shows `unauthorized` | Unlock the phone and accept "Allow USB debugging". If no prompt appears: Developer options → *Revoke USB debugging authorizations*, re-plug. |
| App says **"Cannot reach the server at http://localhost:8085"** | 1) Check `curl http://localhost:8085/products/page?pageno=0&pagesize=1` works on the PC. 2) Run `adb reverse tcp:8085 tcp:8085` again (the tunnel is lost on re-plug/reboot). 3) In the app, *Account → Server settings → Test*. |
| Works over USB but not Wi-Fi | Same network? Firewall rule for 8085? Network profile *Private*? Test the URL in the phone's browser first. Some college Wi-Fi networks block device-to-device traffic, so use USB or a phone hotspot. |
| `503 Service Unavailable` | The gateway is up but the target service isn't registered in Eureka yet. Check <http://localhost:8761> and wait ~30 s. |
| Login says **Invalid email or password** | Wrong credentials, or the user doesn't exist in this database. Sign up first (the very first user becomes ADMIN, per `MyUserServices.createUser`). |
| Logged out automatically | The JWT expires after 7 days (`JwtUtil`). The app logs out when it expires; log in again. |
| **Add to cart says "Product not found"** | CartService only knows products it received through Kafka (`ProductEventConsumer`). Start Kafka **before** creating products, or re-save the product so the event is sent again. |
| **My Orders: "Couldn't load your orders"**, checkout fails with 404 | The gateway has no `/order/**` and `/payment/**` routes yet, see [Orders & payments setup](#-orders--payments-razorpay-setup) step 1. |
| Checkout: **"Online payment is not available right now"** | CartService has no Razorpay keys: set `RAZORPAY_KEY_ID` and `RAZORPAY_KEY_SECRET` (step 2 of the setup) and restart it. Cash on Delivery still works. |
| Razorpay window shows **"Payment not completed. Your order is saved…"** | You closed the window or the payment failed. Open checkout again and tap **Retry payment of ₹X**. |
| Paid, but the order still says *Payment pending* | `/payment/verify` couldn't reach CartService (tunnel gone?). Pull down on **My Orders** to refresh; the app also polls `/payment/poll/{orderId}`. In the Razorpay Dashboard check the payment under *Transactions*. |
| Razorpay works in debug but not in the **release** APK | Make sure `android/app/proguard-rules.pro` exists, then `flutter clean` and build again. |
| Wishlist / saved addresses disappeared | They are saved **on the phone per user** (no backend API yet). Uninstalling the app or *Clear data* removes them; logging in as another user shows that user's list. |
| My review disappeared after restarting the app | Reviews are kept in memory only, exactly like the website (there is no reviews API yet). |
| No search suggestions | `/products/suggestions` doesn't exist in ProductService yet; search itself still works. |
| Product images don't show | Image URLs must be full `http(s)://` URLs the **phone** can reach. A URL like `http://localhost:9000/...` points to the phone itself. Use public URLs (S3/CDN), or `adb reverse` that port too. |
| Xiaomi: `INSTALL_FAILED_USER_RESTRICTED` | Developer options → enable **Install via USB** (and accept the prompt on the phone during install). |
| First build is very slow / Gradle errors | The first build downloads Gradle and dependencies (needs internet). Retry; if it keeps failing run `flutter clean`, then `flutter pub get`, then `flutter run`. |
| "Some Android licenses not accepted" | `flutter doctor --android-licenses` and accept them. |
| Font looks different offline | Jost is downloaded by `google_fonts` on first launch (needs internet once), then cached. |

---

## 🧱 Known backend gaps

These are backend issues (not in this app) that affect both the app and the website:

1. **Gateway routes for orders and payments.** `CorsGlobalConfig.java` in the API Gateway routes
   only `/auth/**`, `/products/**` and `/cart/**`, but the order and payment controllers
   (`/order/**`, `/payment/**`) live in CartService. Add the two routes shown in
   [Orders & payments setup](#-orders--payments-razorpay-setup), step 1.
2. **Search suggestions**: `GET /products/suggestions` isn't implemented in ProductService yet.
3. **Wishlist, saved addresses and reviews** have no backend API yet. Like the website, the app
   keeps the wishlist and addresses on the device (per user; addresses from your past orders are
   added automatically) and keeps reviews in memory, starting from the website's sample reviews.
4. **Profile role**: `/auth/profile` doesn't return `role`; the app reads it from the JWT `roles`
   claim instead.
5. **Colour filter**: the website's Filters panel lists colours, but the products list API
   (`ProductsDto`) doesn't return a product's `color`, and the list endpoints take no filter
   parameters. So the app's Filters sheet offers the category tree (filtered by the server) and
   brands (filtered on the phone from the products loaded so far), but not colours. On the website,
   *Apply* in the Filters panel only logs the choice for now.

> ✅ Fixed in the backend: `CartService.addItem()` used to compare a `String` with an `Optional`, so
> add-to-cart always failed. It now checks `product.isEmpty()`.

---

## 🧾 Command cheat-sheet

```bash
# every time you start working
cd "C:\Users\joshi\OneDrive\Desktop\Sem 6 Project\frontend\Apps\app"
adb devices
adb reverse tcp:8085 tcp:8085
flutter run

# useful extras
flutter devices                       # list connected phones
adb reverse --list                    # show active tunnels
adb reverse --remove-all              # remove tunnels
flutter run --dart-define=API_BASE_URL=http://192.168.1.5:8085   # Wi-Fi mode
flutter analyze                       # static checks
flutter test                          # unit tests
flutter clean; flutter pub get        # fix odd build problems
flutter build apk --release           # release APK
adb logcat -s flutter                 # app logs without flutter run
dart run flutter_launcher_icons       # regenerate app icon
dart run flutter_native_splash:create # regenerate splash
```

---

👤 **Author:** Bhaskar Joshi · [@joshibhaskar684](https://github.com/joshibhaskar684) · Website: <https://www.quicksin.in>
