import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_lab/app.dart';
import 'package:travel_lab/core/format/formatters.dart';
import 'package:travel_lab/core/router/app_router.dart';
import 'package:travel_lab/core/router/routes.dart';
import 'package:travel_lab/core/time/today_provider.dart';
import 'package:travel_lab/core/variant.dart';
import 'package:travel_lab/data/hotels_catalog.dart';
import 'package:travel_lab/features/search/search_params.dart';
import 'package:travel_lab/features/search/search_provider.dart';

import 'test_helpers.dart';

/// Выдача и фильтры в версии v2 (ДЗ4, улучшение 3).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('GolosText')
      ..addFont(rootBundle.load('assets/fonts/GolosText.ttf'));
    await loader.load();
  });

  Future<ProviderContainer> openResults(
    WidgetTester tester, {
    AppVariant variant = AppVariant.v2,
    AccommodationType? type,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        todayProvider.overrideWithValue(DateTime(2026, 10, 26)),
        appVariantProvider.overrideWithValue(variant),
        instantMockApi,
      ],
    );
    addTearDown(container.dispose);
    if (type != null) container.read(searchProvider.notifier).setType(type);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TravelApp()),
    );
    appRouter.go(Routes.results);
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> scrollChips(WidgetTester tester) async {
    await tester.drag(
      find.byKey(const Key('chip_sort')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('v1: строки включённых фильтров и «Сбросить» в шторке нет', (
    tester,
  ) async {
    await openResults(tester, variant: AppVariant.v1);
    await tester.tap(find.byKey(const Key('chip_filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filters_reset')), findsNothing);
    expect(find.text('Применить'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filters_close')));
    await tester.pumpAndSettle();

    await scrollChips(tester);
    await tester.tap(find.byKey(const Key('chip_breakfast')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('active_filters')), findsNothing);
  });

  testWidgets('v2: включённые фильтры над списком, снятие и сброс', (
    tester,
  ) async {
    await openResults(tester);
    expect(find.byKey(const Key('active_filters')), findsNothing);

    await scrollChips(tester);
    await tester.tap(find.byKey(const Key('chip_breakfast')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chip_free_cancel')));
    await tester.pumpAndSettle();

    final both = hotelsCatalog
        .where((h) => h.breakfast && h.freeCancellation)
        .length;
    expect(find.byKey(const Key('active_filter_breakfast')), findsOneWidget);
    expect(find.byKey(const Key('active_filter_free_cancel')), findsOneWidget);
    expect(find.text(formatFoundVariants(both)), findsOneWidget);

    // Крестик на чипе снимает только это условие.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('active_filter_breakfast')),
        matching: find.byIcon(Icons.clear),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('active_filter_breakfast')), findsNothing);
    expect(find.byKey(const Key('active_filter_free_cancel')), findsOneWidget);

    await tester.tap(find.byKey(const Key('active_reset_all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('active_filters')), findsNothing);
  });

  testWidgets('v2: «Сбросить» в шторке очищает черновик и счётчик', (
    tester,
  ) async {
    await openResults(tester);
    await tester.tap(find.byKey(const Key('chip_filters')));
    await tester.pumpAndSettle();

    final all = hotelsCatalog.length;
    final reset = find.byKey(const Key('filters_reset'));
    expect(tester.widget<TextButton>(reset).onPressed, isNull);
    expect(find.text(formatShowVariants(all)), findsOneWidget);

    await tester.tap(find.byKey(const Key('quick_breakfast')));
    await tester.pumpAndSettle();
    final withBreakfast = hotelsCatalog.where((h) => h.breakfast).length;
    expect(find.text(formatFoundOffers(withBreakfast)), findsOneWidget);
    expect(find.text(formatShowVariants(withBreakfast)), findsOneWidget);
    expect(tester.widget<TextButton>(reset).onPressed, isNotNull);

    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.text(formatFoundOffers(all)), findsOneWidget);
    expect(tester.widget<TextButton>(reset).onPressed, isNull);

    // Сброс только в черновике: закрытие крестиком ничего не применило.
    await tester.tap(find.byKey(const Key('filters_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('active_filters')), findsNothing);
  });

  testWidgets('v2: пустая выдача называет причину и предлагает выход', (
    tester,
  ) async {
    await openResults(tester, type: AccommodationType.apartments);
    await scrollChips(tester);
    await tester.tap(find.byKey(const Key('chip_breakfast')));
    await tester.pumpAndSettle();

    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(find.byKey(const Key('active_filter_breakfast')), findsOneWidget);
    final hint = tester.widget<Text>(find.byKey(const Key('empty_hint')));
    expect(hint.data, contains('С завтраком'));
    expect(find.byKey(const Key('change_dates')), findsOneWidget);
    expect(find.byKey(const Key('reset_filters')), findsOneWidget);

    await tester.tap(find.byKey(const Key('relax_filter')));
    await tester.pumpAndSettle();
    expect(find.text('Ничего не найдено'), findsNothing);
    expect(find.byKey(const Key('hotel_card_5')), findsOneWidget);
  });

  testWidgets('v2: «Сбросить все фильтры» из пустой выдачи', (tester) async {
    await openResults(tester, type: AccommodationType.apartments);
    await scrollChips(tester);
    await tester.tap(find.byKey(const Key('chip_breakfast')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reset_filters')));
    await tester.pumpAndSettle();
    expect(find.text('Ничего не найдено'), findsNothing);
    expect(find.byKey(const Key('active_filters')), findsNothing);
  });
}
