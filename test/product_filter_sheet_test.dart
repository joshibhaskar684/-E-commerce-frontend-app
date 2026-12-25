import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick/models/category_node.dart';
import 'package:quick/screens/products/product_filter_sheet.dart';

/// Opens the real Filters sheet with a fixed category tree (no backend).
void main() {
  const tree = [
    CategoryNode(id: '1', name: 'Electronics', children: [
      CategoryNode(id: '2', name: 'Mobiles'),
      CategoryNode(id: '3', name: 'Laptops'),
    ]),
    CategoryNode(id: '4', name: 'Books'),
  ];

  /// Pumps a page with an "open" button; [onClosed] gets what the sheet returned.
  Future<void> openSheet(
    WidgetTester tester, {
    required void Function(ProductFilters?) onClosed,
    ProductFilters current = const ProductFilters(),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async => onClosed(await showProductFilterSheet(
                  context,
                  current: current,
                  brands: const ['Nova', 'Zest'],
                  loadTree: () async => tree,
                )),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('picking a sub-category and pressing Apply returns it', (tester) async {
    ProductFilters? result;
    var closed = false;
    await openSheet(tester, onClosed: (r) {
      result = r;
      closed = true;
    });

    expect(find.text('Filters'), findsOneWidget);
    expect(find.text('Mobiles'), findsNothing, reason: 'branches start closed');
    await tester.tap(find.text('Electronics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mobiles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(result?.category, 'Mobiles');
    expect(result?.brand, isNull);
  });

  testWidgets('Apply with nothing chosen asks for a filter and stays open', (tester) async {
    var closed = false;
    await openSheet(tester, onClosed: (_) => closed = true);

    await tester.tap(find.text('Apply'));
    await tester.pump();

    expect(find.text('Please select a filter'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('the current category is shown, and Clear all + Apply removes the filters', (tester) async {
    ProductFilters? result;
    await openSheet(
      tester,
      current: const ProductFilters(category: 'mobiles', brand: 'Nova'),
      onClosed: (r) => result = r,
    );

    // Its branch is opened and its checkbox ticked.
    final mobiles = tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'Mobiles'));
    expect(mobiles.value, isTrue);

    await tester.tap(find.text('Clear all'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.isEmpty, isTrue);
  });

  testWidgets('a brand can be picked from the Brands section', (tester) async {
    ProductFilters? result;
    await openSheet(tester, onClosed: (r) => result = r);

    expect(find.text('Zest'), findsNothing, reason: 'the section starts closed');
    await tester.tap(find.text('Brands'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zest'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(result?.brand, 'Zest');
    expect(result?.category, isNull);
  });

  testWidgets('closing the sheet returns nothing', (tester) async {
    var closed = false;
    ProductFilters? result = const ProductFilters(brand: 'x');
    await openSheet(tester, onClosed: (r) {
      result = r;
      closed = true;
    });

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(result, isNull);
  });
}
