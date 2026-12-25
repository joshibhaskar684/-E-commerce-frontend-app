# Keep rules for release builds (Flutter adds this file to R8 automatically).

# Razorpay Checkout (razorpay_flutter) — rules from Razorpay's Android docs.
# Without them the payment window can fail to open or never report back in
# `flutter build apk --release`.
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}

# Razorpay pulls in Google Pay classes it only uses when that app is present.
-dontwarn com.google.android.apps.nbu.paisa.inapp.client.api.**
