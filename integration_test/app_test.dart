import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:product_catalog/main.dart' as app;
import 'package:product_catalog/presentation/widgets/product_card.dart';
import 'package:product_catalog/presentation/widgets/shimmer_box.dart';
import 'package:product_catalog/presentation/widgets/state_views.dart';

/// Drives the real app on a real device against the live API.
///
/// Widget tests use a fake text input channel and a fake repository, which is
/// why the "only one letter" search bug slipped through them. Everything here
/// runs against the real thing.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Waits for real product cards, not skeleton placeholders.
  ///
  /// pumpAndSettle cannot be used because the shimmer animates forever. The
  /// skeleton also renders Cards, so ProductCard is the reliable marker.
  Future<bool> waitForProducts(WidgetTester tester, {int seconds = 10}) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(ProductCard).evaluate().isNotEmpty) return true;
    }
    debugPrint('TIMEOUT: cards=${find.byType(Card).evaluate().length} '
        'skeleton=${find.byType(ProductListSkeleton).evaluate().length} '
        'error=${find.byType(ErrorView).evaluate().length} '
        'empty=${find.byType(EmptyView).evaluate().length}');
    return false;
  }

  Future<void> pumpFor(WidgetTester tester, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // One app launch, one continuous session. Relaunching per test leaves the
  // binding in a state where the widget tree is not rebuilt.
  testWidgets('full manual QA pass against the live API', (tester) async {
    app.main();
    await tester.pump(const Duration(milliseconds: 100));

    // --- 1. Initial load -------------------------------------------------
    final loaded = await waitForProducts(tester);
    final initialCards = find.byType(ProductCard).evaluate().length;
    debugPrint('STEP 1 list loaded: $loaded, $initialCards cards');
    expect(loaded, isTrue, reason: 'the API should return products');
    expect(initialCards, greaterThan(0));

    // --- 2. Typing a multi-character query --------------------------------
    final field = find.byType(TextField);
    expect(field, findsOneWidget, reason: 'search field should be present');

    await tester.tap(field);
    await tester.pump(const Duration(milliseconds: 400));

    final controller = tester.widget<TextField>(field).controller!;
    for (final ch in 'phone'.split('')) {
      tester.testTextInput.enterText(controller.text + ch);
      await tester.pump(const Duration(milliseconds: 200));

      final text = tester.widget<TextField>(field).controller!.text;
      final focused = tester.widget<TextField>(field).focusNode?.hasFocus;
      debugPrint('STEP 2 typed "$ch" -> "$text" (focus=$focused)');

      expect(text, isNotEmpty,
          reason: 'field must not reset after typing "$ch"');
    }

    final typed = tester.widget<TextField>(field).controller!.text;
    debugPrint('STEP 2 final text: "$typed"');
    expect(typed, 'phone', reason: 'every character must be retained');

    // --- 3. Search results arrive ----------------------------------------
    await pumpFor(tester, 3000);
    final searchCards = find.byType(ProductCard).evaluate().length;
    final searchEmpty = find.byType(EmptyView).evaluate().isNotEmpty;
    debugPrint('STEP 3 search results: $searchCards cards, empty=$searchEmpty');
    expect(searchCards + (searchEmpty ? 1 : 0), greaterThan(0),
        reason: 'search should render results or an empty state');

    // --- 4. Clearing search restores the list -----------------------------
    final clearButton = find.byIcon(Icons.close_rounded);
    if (clearButton.evaluate().isNotEmpty) {
      await tester.tap(clearButton.first, warnIfMissed: false);
      await pumpFor(tester, 2500);
      final restored = find.byType(ProductCard).evaluate().length;
      debugPrint('STEP 4 after clear: $restored cards');
      expect(restored, greaterThan(0), reason: 'clearing must restore the list');
    }

    // --- 5. Scroll to load more -------------------------------------------
    final beforeScroll = find.byType(ProductCard).evaluate().length;
    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 150));
    }
    await pumpFor(tester, 3000);
    final afterScroll = find.byType(ProductCard).evaluate().length;
    debugPrint('STEP 5 pagination: $beforeScroll -> $afterScroll cards');
    expect(afterScroll, greaterThan(0));

    // --- 6. Pull to refresh keeps data ------------------------------------
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1200);
    await pumpFor(tester, 4000);

    final afterRefresh = find.byType(ProductCard).evaluate().length;
    final refreshError = find.byType(ErrorView).evaluate().isNotEmpty;
    debugPrint('STEP 6 after refresh: $afterRefresh cards, errorView=$refreshError');
    expect(afterRefresh, greaterThan(0),
        reason: 'a refresh must not wipe the list');
  });
}
