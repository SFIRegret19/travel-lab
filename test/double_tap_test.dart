import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_lab/app.dart';
import 'package:travel_lab/core/router/app_router.dart';
import 'package:travel_lab/core/router/routes.dart';
import 'package:travel_lab/core/time/today_provider.dart';
import 'package:travel_lab/core/variant.dart';
import 'package:travel_lab/features/results/widgets/hotel_result_card.dart';

import 'test_helpers.dart';

/// Быстрый повторный тап по карточке отеля (ДЗ4, проблема 6).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('GolosText')
      ..addFont(rootBundle.load('assets/fonts/GolosText.ttf'));
    await loader.load();
  });

  Future<void> doubleTapFirstCard(WidgetTester tester, AppVariant v) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        todayProvider.overrideWithValue(DateTime(2026, 10, 26)),
        appVariantProvider.overrideWithValue(v),
        instantMockApi,
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TravelApp()),
    );
    appRouter.go(Routes.results);
    await tester.pumpAndSettle();

    final card = find.byType(HotelResultCard).first;
    // Два тапа в пределах одного кадра (без pump между ними): с паузой хотя бы
    // в кадр выдача уже под экраном отеля, и второй тап по ней не попадает.
    await tester.tap(card, warnIfMissed: false);
    await tester.tap(card, warnIfMissed: false);
    await tester.pumpAndSettle();

    // Один «назад» из карточки отеля.
    await tester.tap(find.byKey(const Key('hotel_back')).first);
    await tester.pumpAndSettle();
  }

  testWidgets('v1: двойной тап открывает карточку дважды', (tester) async {
    await doubleTapFirstCard(tester, AppVariant.v1);
    // После одного «назад» всё ещё карточка отеля, а не выдача.
    expect(find.byKey(const Key('hotel_scroll')), findsOneWidget);
  });

  testWidgets('v2: двойной тап открывает карточку один раз', (tester) async {
    await doubleTapFirstCard(tester, AppVariant.v2);
    expect(find.byKey(const Key('hotel_scroll')), findsNothing);
    expect(find.byType(HotelResultCard), findsWidgets);
  });
}
