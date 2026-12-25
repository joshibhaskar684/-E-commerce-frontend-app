/// Store policies, copied from the website (src/app/(public)/policy/**)
/// so they can be read inside the app without opening a browser.
library;

const supportEmail = 'support@quicksin.in';
const siteUrl = 'https://quicksin.in';

/// One piece of a policy section: a paragraph, a bullet list or a link to
/// another policy.
class PolicyBlock {
  const PolicyBlock.p(this.text)
      : items = const [],
        linkSlug = null;
  const PolicyBlock.list(this.items)
      : text = '',
        linkSlug = null;

  /// "See our Refund Policy" style link to another policy page.
  const PolicyBlock.link(this.text, String this.linkSlug) : items = const [];

  final String text;
  final List<String> items;
  final String? linkSlug;

  bool get isList => items.isNotEmpty;
  bool get isLink => linkSlug != null;
}

class PolicySection {
  const PolicySection(this.title, this.blocks);
  final String title;
  final List<PolicyBlock> blocks;
}

class Policy {
  const Policy({
    required this.slug,
    required this.title,
    required this.description,
    required this.intro,
    required this.sections,
    this.contactLabel = 'If you have any questions, please contact us:',
    this.contactTitle = 'Contact Us',
  });

  final String slug;
  final String title;

  /// One-line summary shown on the policies list.
  final String description;
  final String intro;
  final List<PolicySection> sections;
  final String contactLabel;

  /// Heading of the closing contact block (Privacy and Terms number it).
  final String contactTitle;

  static Policy? bySlug(String slug) {
    for (final p in all) {
      if (p.slug == slug) return p;
    }
    return null;
  }

  static const all = [
    Policy(
      slug: 'privacy',
      title: 'Privacy Policy',
      description: 'How we collect, use and protect your personal data.',
      intro: 'Welcome to Quick (quicksin.in). Your privacy is important to us. This Privacy Policy explains how we '
          'collect, use, disclose, and safeguard your information when you visit our website.',
      contactLabel: 'If you have any questions about this Privacy Policy, please contact us:',
      contactTitle: '9. Contact Us',
      sections: [
        PolicySection('1. Information We Collect', [
          PolicyBlock.p('We may collect personal information such as your name, email address, phone number, shipping '
              'address, billing details, and payment information when you make a purchase or create an account.'),
          PolicyBlock.p('We may also collect non-personal information such as browser type, IP address, device '
              'information, and browsing behavior through cookies and analytics tools.'),
        ]),
        PolicySection('2. How We Use Your Information', [
          PolicyBlock.list([
            'To process and fulfill your orders',
            'To improve our website and customer experience',
            'To send order updates and promotional emails',
            'To prevent fraud and enhance security',
          ]),
        ]),
        PolicySection('3. Sharing Your Information', [
          PolicyBlock.p('We do not sell your personal information. However, we may share your information with trusted '
              'third parties such as payment gateways, shipping partners, and analytics providers to operate our '
              'business effectively.'),
        ]),
        PolicySection('4. Cookies & Tracking Technologies', [
          PolicyBlock.p('Quick uses cookies to enhance user experience, analyze traffic, and personalize content. You can '
              'disable cookies in your browser settings, but some features of the website may not function properly.'),
        ]),
        PolicySection('5. Data Security', [
          PolicyBlock.p('We implement reasonable security measures to protect your personal information. However, no '
              'method of transmission over the internet is 100% secure.'),
        ]),
        PolicySection('6. Your Rights', [
          PolicyBlock.p('You have the right to access, update, or delete your personal information. To make such '
              'requests, please contact us using the details provided below.'),
        ]),
        PolicySection('7. Third-Party Links', [
          PolicyBlock.p('Our website may contain links to third-party websites. We are not responsible for the privacy '
              'practices of those websites.'),
        ]),
        PolicySection('8. Changes to This Policy', [
          PolicyBlock.p('We may update this Privacy Policy from time to time. Changes will be posted on this page with '
              'an updated revision date.'),
        ]),
      ],
    ),
    Policy(
      slug: 'terms',
      title: 'Terms & Conditions',
      description: 'The rules that apply when you use Quick.',
      intro: 'Welcome to Quick (quicksin.in). By accessing or using our website, you agree to be bound by these Terms '
          '& Conditions. Please read them carefully before making a purchase.',
      contactLabel: 'If you have any questions about these Terms & Conditions, please contact us at:',
      contactTitle: '10. Contact Information',
      sections: [
        PolicySection('1. General Information', [
          PolicyBlock.p('Quick is an ecommerce platform that sells products directly to customers. By using our '
              'website, you confirm that you are at least 18 years old or accessing the site under the supervision '
              'of a parent or guardian.'),
        ]),
        PolicySection('2. Products & Pricing', [
          PolicyBlock.p('All products listed on Quick are subject to availability. We reserve the right to change '
              'prices, product descriptions, and availability at any time without prior notice.'),
          PolicyBlock.p('We strive to display product colors and images accurately, but we cannot guarantee that your '
              'device screen will reflect exact colors.'),
        ]),
        PolicySection('3. Orders & Payments', [
          PolicyBlock.p('By placing an order, you agree that all information provided is accurate and complete. Quick '
              'reserves the right to cancel or refuse any order if fraud or unauthorized activity is suspected.'),
          PolicyBlock.p('Payments must be completed at checkout using the available payment methods listed on the '
              'website.'),
        ]),
        PolicySection('4. Shipping & Delivery', [
          PolicyBlock.p('Delivery timelines are estimates and may vary depending on location and unforeseen '
              'circumstances. Quick is not responsible for delays caused by courier services or external factors.'),
        ]),
        PolicySection('5. Returns & Refunds', [
          PolicyBlock.p('Customers may request returns or refunds according to our Return Policy. Products must be '
              'returned unused and in original packaging within the specified return window.'),
        ]),
        PolicySection('6. User Conduct', [
          PolicyBlock.p('You agree not to misuse the website, attempt unauthorized access, or engage in fraudulent '
              'activities. Any violation may result in termination of your access to Quick.'),
        ]),
        PolicySection('7. Intellectual Property', [
          PolicyBlock.p('All content on this website, including logos, text, graphics, and images, is the property of '
              'Quick and may not be used without permission.'),
        ]),
        PolicySection('8. Limitation of Liability', [
          PolicyBlock.p('Quick shall not be liable for any indirect, incidental, or consequential damages arising from '
              'the use of our website or products.'),
        ]),
        PolicySection('9. Changes to Terms', [
          PolicyBlock.p('We reserve the right to update these Terms & Conditions at any time. Continued use of the '
              'website after changes constitutes acceptance of the updated terms.'),
        ]),
      ],
    ),
    Policy(
      slug: 'shipping',
      title: 'Shipping Policy',
      description: 'Delivery timelines, charges and tracking.',
      intro: 'This Shipping Policy explains how Quick (quicksin.in) processes, packs and delivers your orders across '
          'India.',
      contactLabel: 'For any shipping or delivery related query, reach us at:',
      sections: [
        PolicySection('1. Order Processing', [
          PolicyBlock.p('Orders are processed within 1–2 business days of successful payment or confirmation of a Cash '
              'on Delivery order. Orders placed on Sundays or public holidays are processed on the next working day.'),
          PolicyBlock.p('You will receive an order confirmation email as soon as the order is placed, and a dispatch '
              'notification once the package leaves our warehouse.'),
        ]),
        PolicySection('2. Delivery Timelines', [
          PolicyBlock.list([
            'Metro cities: 2–4 business days after dispatch',
            'Other cities and towns: 4–7 business days after dispatch',
            'Remote and hard-to-reach locations: 7–10 business days after dispatch',
          ]),
          PolicyBlock.p('These timelines are estimates. Delays may occur due to weather, strikes, courier disruptions, '
              'regional restrictions or other events outside our control.'),
        ]),
        PolicySection('3. Shipping Charges', [
          PolicyBlock.p('Shipping charges, if applicable, are calculated at checkout based on the delivery pincode, '
              'order value and product weight. Any free shipping offer will be shown on the cart page before you pay.'),
        ]),
        PolicySection('4. Order Tracking', [
          PolicyBlock.p('Once your order is dispatched, a tracking ID and courier partner link are shared over email and '
              'SMS. You can also track the status of every order from the Orders section of your Quick account.'),
        ]),
        PolicySection('5. Serviceable Locations', [
          PolicyBlock.p('We currently deliver only within India. If your pincode is not serviceable, it will be flagged '
              'at checkout and you will not be able to place the order for that address.'),
        ]),
        PolicySection('6. Failed or Undelivered Deliveries', [
          PolicyBlock.p('Our courier partners make up to three delivery attempts. If the package cannot be delivered '
              'because the address is incorrect, incomplete or nobody is available to receive it, the shipment is '
              'returned to us. In such cases, shipping charges are non-refundable and may be deducted from any '
              'refund issued.'),
        ]),
        PolicySection('7. Damaged or Missing Packages', [
          PolicyBlock.p('Please do not accept a package that appears tampered with or damaged. If you notice a problem '
              'after delivery, report it within 48 hours with photographs of the package and product so we can '
              'raise a claim with the courier partner.'),
        ]),
      ],
    ),
    Policy(
      slug: 'returns',
      title: 'Return & Exchange',
      description: 'How to return or exchange a product you received.',
      intro: 'We want you to be happy with what you buy from Quick. If a product is not right for you, this policy '
          'explains when and how you can return or exchange it.',
      contactLabel: 'For help with a return or exchange, contact us at:',
      sections: [
        PolicySection('1. Return Window', [
          PolicyBlock.p('Most products can be returned within 7 days of delivery. The exact return window for a product '
              'is shown on its product page and may be shorter for certain categories.'),
        ]),
        PolicySection('2. Eligibility Conditions', [
          PolicyBlock.list([
            'The product is unused, unwashed and undamaged',
            'All original tags, labels and accessories are intact',
            'The product is returned in its original packaging',
            'Free items or combo components that came with the product are also returned',
            'Proof of purchase (order ID or invoice) is available',
          ]),
        ]),
        PolicySection('3. Non-Returnable Items', [
          PolicyBlock.p('For hygiene and safety reasons, the following are not eligible for return or exchange unless '
              'they arrive damaged or incorrect:'),
          PolicyBlock.list([
            'Innerwear, lingerie and socks',
            'Personal care, cosmetics and grooming products',
            'Perishable and food items',
            'Customised or made-to-order products',
            'Digital products, gift cards and vouchers',
            "Products marked 'Non-returnable' on the product page",
          ]),
        ]),
        PolicySection('4. How to Raise a Return', [
          PolicyBlock.list([
            'Go to Account → Orders and open the order you want to return',
            "Select the item and choose 'Return' or 'Exchange', then pick a reason",
            'Upload clear photographs if the item is damaged, defective or incorrect',
            'Our team reviews the request, usually within 24–48 hours',
            'Once approved, a reverse pickup is scheduled at your address',
          ]),
          PolicyBlock.p('If reverse pickup is not available at your pincode, we will ask you to self-ship the product '
              'and reimburse reasonable courier charges after verification.'),
        ]),
        PolicySection('5. Exchanges', [
          PolicyBlock.p('Exchanges are offered for size or colour variants of the same product, subject to stock '
              'availability. If the requested variant is unavailable, the return is converted into a refund as per '
              'our Refund Policy.'),
          PolicyBlock.link('Read the Refund Policy', 'refund'),
        ]),
        PolicySection('6. Quality Check', [
          PolicyBlock.p('Every returned item goes through a quality check at our warehouse. If the product fails the '
              'check — for example, it shows signs of use, is missing parts or does not match the item ordered — the '
              'return is rejected and the product is shipped back to you.'),
        ]),
        PolicySection('7. Damaged, Defective or Wrong Items', [
          PolicyBlock.p('Report damaged, defective or wrong deliveries within 48 hours of receiving the order. These are '
              'picked up free of cost and replaced or refunded in full, including shipping charges.'),
        ]),
      ],
    ),
    Policy(
      slug: 'refund',
      title: 'Refund Policy',
      description: 'When refunds are issued and how long they take.',
      intro: 'This policy explains when Quick issues a refund, how the money is returned to you, and how long it takes.',
      contactLabel: 'For refund related queries, contact us at:',
      sections: [
        PolicySection('1. When a Refund Is Issued', [
          PolicyBlock.list([
            'An approved return passes our quality check',
            'You cancel an order before it is dispatched',
            'The order is undeliverable or lost in transit',
            'A product is out of stock after payment and cannot be fulfilled',
            'A duplicate or failed payment is debited from your account',
          ]),
        ]),
        PolicySection('2. Refund Mode', [
          PolicyBlock.p('Prepaid orders are refunded to the original payment method — the same card, UPI ID, wallet or '
              'bank account used at checkout. For Cash on Delivery orders, the refund is credited to the bank '
              'account details you share with our support team.'),
        ]),
        PolicySection('3. Refund Timelines', [
          PolicyBlock.list([
            'Refund initiated within 2 business days of return approval or cancellation',
            'UPI and wallets: 1–3 business days after initiation',
            'Credit and debit cards: 5–7 business days after initiation',
            'Net banking and bank transfers: 5–10 business days after initiation',
          ]),
          PolicyBlock.p('Once the refund is initiated from our side, the actual credit time depends on your bank or '
              'payment provider.'),
        ]),
        PolicySection('4. Deductions', [
          PolicyBlock.p('Shipping charges and Cash on Delivery handling fees already paid are non-refundable, except when '
              'the return is caused by a damaged, defective or incorrect product. Charges for failed deliveries due '
              'to an incorrect address or repeated unavailability may also be deducted.'),
        ]),
        PolicySection('5. Partial Refunds', [
          PolicyBlock.p('If you return only part of a multi-item order, the refund covers the value of the returned '
              'items. Discounts applied at the order level are adjusted proportionately, and a promotion that '
              'required a minimum order value may be reversed if the remaining order no longer qualifies.'),
        ]),
        PolicySection('6. Failed Payments', [
          PolicyBlock.p('If money is debited but the order is not confirmed, the amount is usually auto-reversed by your '
              'bank within 5–7 business days. If it is not, share the transaction reference with us and we will '
              'follow it up with the payment gateway.'),
        ]),
        PolicySection('7. Refund Not Received', [
          PolicyBlock.p('If the refund timeline above has passed, first check your bank statement and the refund '
              'reference shared with you. If the amount is still missing, contact us with your order ID and we will '
              'investigate.'),
        ]),
      ],
    ),
    Policy(
      slug: 'cancellation',
      title: 'Cancellation Policy',
      description: 'Cancelling an order before it is delivered.',
      intro: 'Plans change. This policy explains how you can cancel an order on Quick and the situations in which we '
          'may cancel one.',
      contactLabel: 'Need help cancelling an order? Contact us at:',
      sections: [
        PolicySection('1. Cancellation by You', [
          PolicyBlock.p('You can cancel an order free of cost any time before it is dispatched. Open Account → Orders, '
              'select the order and choose Cancel Order. Once the order is handed over to our courier partner, the '
              'cancel option is no longer available.'),
        ]),
        PolicySection('2. Partial Cancellation', [
          PolicyBlock.p('Individual items in a multi-item order can be cancelled as long as that item has not been '
              'dispatched. Order-level discounts are recalculated on the remaining items after a partial '
              'cancellation.'),
        ]),
        PolicySection('3. After Dispatch', [
          PolicyBlock.p('If your order has already shipped, you can refuse the delivery or raise a return once it '
              'arrives, as per our Return & Exchange Policy.'),
          PolicyBlock.link('Read the Return & Exchange Policy', 'returns'),
        ]),
        PolicySection('4. Cancellation by Quick', [
          PolicyBlock.p('We may cancel an order, in whole or in part, when:'),
          PolicyBlock.list([
            'The product is out of stock or has been discontinued',
            'There is a pricing, description or listing error',
            'The delivery address is outside our serviceable area',
            'The payment is not authorised or is flagged as suspicious',
            'We suspect fraud, resale or abuse of promotional offers',
            'Repeated Cash on Delivery orders from the account have been refused',
          ]),
          PolicyBlock.p('If we cancel a prepaid order, the full amount is refunded as per our Refund Policy. We will '
              'inform you over email or SMS whenever this happens.'),
          PolicyBlock.link('Read the Refund Policy', 'refund'),
        ]),
        PolicySection('5. Refund on Cancellation', [
          PolicyBlock.p('Refunds for cancelled prepaid orders are initiated within 2 business days and credited to the '
              'original payment method within the timelines listed in the Refund Policy.'),
        ]),
      ],
    ),
    Policy(
      slug: 'cookies',
      title: 'Cookie Policy',
      description: 'Cookies we use and how to control them.',
      intro: 'This Cookie Policy explains what cookies are, which ones Quick (quicksin.in) uses, and how you can control '
          'them. It should be read together with our Privacy Policy.',
      contactLabel: 'For questions about our use of cookies, contact us at:',
      sections: [
        PolicySection('1. What Are Cookies', [
          PolicyBlock.p('Cookies are small text files stored on your device when you visit a website. They let the site '
              'remember your actions and preferences over time, so you do not have to re-enter them on every page or '
              'visit. We also use similar technologies such as local storage and pixels.'),
        ]),
        PolicySection('2. Types of Cookies We Use', [
          PolicyBlock.list([
            'Essential cookies — keep you signed in, remember your cart and secure the checkout. The site cannot work '
                'without these.',
            'Preference cookies — remember your language, theme and recently viewed products.',
            'Analytics cookies — help us understand which pages are used, so we can improve them.',
            'Marketing cookies — used to show relevant offers and measure campaign performance.',
          ]),
        ]),
        PolicySection('3. Third-Party Cookies', [
          PolicyBlock.p('Some cookies are set by our service providers — analytics tools, payment gateways and '
              'advertising partners — when their content or scripts load on our pages. These providers process data '
              'under their own privacy policies.'),
        ]),
        PolicySection('4. How Long Cookies Last', [
          PolicyBlock.p('Session cookies are deleted when you close your browser. Persistent cookies remain on your '
              'device until they expire or you delete them, typically between a few days and a year depending on '
              'their purpose.'),
        ]),
        PolicySection('5. Managing Cookies', [
          PolicyBlock.p('You can delete or block cookies through your browser settings, and most browsers let you block '
              'third-party cookies specifically. Please note that blocking essential cookies will break sign-in, cart '
              'and checkout functionality on Quick.'),
        ]),
        PolicySection('6. Changes to This Policy', [
          PolicyBlock.p('We may update this Cookie Policy as we add or remove services. Changes are posted on this page '
              'with a revised date at the top.'),
          PolicyBlock.link('Read the Privacy Policy', 'privacy'),
        ]),
      ],
    ),
    Policy(
      slug: 'payment-security',
      title: 'Payment & Security',
      description: 'Accepted payment methods and how we keep them safe.',
      intro: 'This policy covers the payment methods accepted on Quick and the measures we take to keep your '
          'transactions safe.',
      contactLabel: 'To report a payment or security concern, contact us at:',
      sections: [
        PolicySection('1. Accepted Payment Methods', [
          PolicyBlock.list([
            'UPI (Google Pay, PhonePe, Paytm and other UPI apps)',
            'Credit and debit cards (Visa, Mastercard, RuPay, American Express)',
            'Net banking from major Indian banks',
            'Wallets supported by our payment gateway',
            'Cash on Delivery, where available for your pincode',
          ]),
        ]),
        PolicySection('2. Pricing and Taxes', [
          PolicyBlock.p('All prices are listed in Indian Rupees (INR) and are inclusive of applicable taxes unless stated '
              'otherwise. Any shipping charge or Cash on Delivery handling fee is shown separately at checkout before '
              'you pay.'),
        ]),
        PolicySection('3. Payment Security', [
          PolicyBlock.p('Payments are processed by PCI-DSS compliant payment gateways over an encrypted HTTPS '
              'connection. Quick does not store your full card number, CVV or UPI PIN on its servers — this data is '
              'handled entirely by the payment gateway.'),
        ]),
        PolicySection('4. Account Security', [
          PolicyBlock.p('Your account is protected by your password and, where enabled, by one-time passwords. Keep your '
              'credentials confidential and sign out on shared devices. You are responsible for activity carried out '
              'through your account.'),
        ]),
        PolicySection('5. Fraud Prevention', [
          PolicyBlock.p('We monitor transactions for unusual patterns and may hold, verify or cancel an order that '
              'appears fraudulent. We may also request additional verification before dispatching high-value '
              'orders.'),
        ]),
        PolicySection('6. Beware of Phishing', [
          PolicyBlock.p('Quick will never ask you for your password, card CVV, UPI PIN or an OTP over a call, email or '
              'message. Do not share these with anyone claiming to represent us, and report such attempts to our '
              'support team immediately.'),
        ]),
        PolicySection('7. Failed Transactions', [
          PolicyBlock.p('If an amount is debited without the order being confirmed, it is normally reversed by your bank '
              'within 5–7 business days. See our Refund Policy for details.'),
          PolicyBlock.link('Read the Refund Policy', 'refund'),
        ]),
      ],
    ),
    Policy(
      slug: 'disclaimer',
      title: 'Disclaimer',
      description: 'Limits of the information published on this website.',
      intro: 'The information on Quick (quicksin.in) is published in good faith and for general information only. This '
          'disclaimer explains the limits of what we can guarantee.',
      contactLabel: 'For questions about this disclaimer, contact us at:',
      sections: [
        PolicySection('1. Product Information', [
          PolicyBlock.p('We make every effort to describe products accurately, but we do not warrant that descriptions, '
              'specifications, images or other content are error-free or current. Product images are for '
              'representation and the actual colour or packaging may vary slightly.'),
        ]),
        PolicySection('2. Pricing Errors', [
          PolicyBlock.p('If a product is listed at an incorrect price due to a typographical or system error, we reserve '
              'the right to cancel the affected order and refund any amount paid, even after the order is confirmed.'),
        ]),
        PolicySection('3. No Professional Advice', [
          PolicyBlock.p("Content on this website, including blogs, guides and product usage notes, is not medical, legal, "
              "financial or other professional advice. Always read the manufacturer's instructions and consult a "
              'qualified professional where appropriate.'),
        ]),
        PolicySection('4. External Links', [
          PolicyBlock.p('Our website may link to third-party sites. We do not control their content, products or '
              'practices, and their inclusion does not imply an endorsement. Visiting them is at your own risk.'),
        ]),
        PolicySection('5. Reviews and User Content', [
          PolicyBlock.p('Ratings and reviews reflect the personal opinions of individual customers, not those of Quick. '
              'We may remove content that is abusive, misleading or violates our terms.'),
        ]),
        PolicySection('6. Availability of the Website', [
          PolicyBlock.p('The website is provided on an "as is" and "as available" basis. We do not guarantee '
              'uninterrupted or error-free operation, and we may suspend access for maintenance without prior '
              'notice.'),
        ]),
        PolicySection('7. Limitation of Liability', [
          PolicyBlock.p('To the extent permitted by law, Quick is not liable for any indirect, incidental or '
              'consequential loss arising from the use of this website or reliance on its content. Nothing here '
              'limits liability that cannot be excluded under applicable law.'),
        ]),
      ],
    ),
  ];
}
