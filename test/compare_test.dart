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
import 'package:travel_lab/data/models/hotel.dart';
import 'package:travel_lab/features/compare/compare_rows.dart';
import 'package:travel_lab/features/compare/compare_state.dart';

import 'test_helpers.dart';

Hotel hotel(
  String id, {
  int price = 1000,
  double rating = 4,
  double km = 1,
  int stars = 0,
  MealPlan meal = MealPlan.none,
  bool cancel = false,
  bool wifi = true,
  bool parking = false,
}) {
  return Hotel(
    id: id,
    name: id,
    rating: rating,
    street: '',
    type: 'Отель',
    price: price,
    distanceKm: km,
    stars: stars,
    meal: meal,
    freeCancellation: cancel,
    wifi: wifi,
    parking: parking,
  );
}

CompareRow row(List<CompareRow> rows, String label) =>
    rows.firstWhere((r) => r.label == label);

/// Сравнение отелей в версии v2 (ДЗ4, улучшение 1).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('GolosText')
      ..addFont(rootBundle.load('assets/fonts/GolosText.ttf'));
    await loader.load();
  });

  group('строки таблицы', () {
    test('лучшее значение: дешевле, выше рейтинг, ближе, больше звёзд', () {
      final rows = compareRows([
        hotel('a', price: 1000, rating: 4.1, km: 3, stars: 3),
        hotel('b', price: 2000, rating: 4.9, km: 1, stars: 5),
      ], 1);
      expect(row(rows, 'Цена за 1 ночь').best, {0});
      expect(row(rows, 'Рейтинг').best, {1});
      expect(row(rows, 'До центра').best, {1});
      expect(row(rows, 'Звёзды').best, {1});
      expect(row(rows, 'Рейтинг').values, ['4,1', '4,9']);
      expect(row(rows, 'До центра').values, ['3,0 км', '1,0 км']);
    });

    test('цена за весь срок, как на карточках выдачи', () {
      final rows = compareRows([hotel('a', price: 1000), hotel('b')], 3);
      expect(row(rows, 'Цена за 3 ночи').values.first, formatPrice(3000));
    });

    test('одинаковые значения не подсвечиваются', () {
      final rows = compareRows([hotel('a'), hotel('b')], 1);
      expect(rows.every((r) => r.best.isEmpty), isTrue);
    });

    test('при равенстве лучших подсвечиваются все', () {
      final rows = compareRows([
        hotel('a', price: 500),
        hotel('b', price: 500),
        hotel('c', price: 900),
      ], 1);
      expect(row(rows, 'Цена за 1 ночь').best, {0, 1});
    });

    test('да/нет: лучшее «да», только если значения разные', () {
      final rows = compareRows([
        hotel('a', cancel: true, parking: true, wifi: false),
        hotel('b', cancel: false, parking: true, wifi: true),
      ], 1);
      expect(row(rows, 'Бесплатная отмена').best, {0});
      expect(row(rows, 'Wi-Fi').best, {1});
      expect(row(rows, 'Парковка').best, isEmpty);
      expect(row(rows, 'Бесплатная отмена').values, ['да', 'нет']);
    });

    test('питание: чем богаче, тем лучше; «без питания» — «нет»', () {
      final rows = compareRows([
        hotel('a'),
        hotel('b', meal: MealPlan.breakfast),
        hotel('c', meal: MealPlan.allInclusive),
      ], 1);
      final meal = row(rows, 'Питание');
      expect(meal.best, {2});
      expect(meal.values, ['нет', 'завтрак', 'всё включено']);
    });
  });

  group('выбор отелей', () {
    test('не больше трёх, повторное нажатие снимает отметку', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(compareProvider, (_, _) {});
      final n = container.read(compareProvider.notifier);

      expect(n.toggle(hotel('a')), isTrue);
      expect(n.toggle(hotel('b')), isTrue);
      expect(n.toggle(hotel('c')), isTrue);
      expect(n.toggle(hotel('d')), isFalse);
      expect(container.read(compareProvider).map((h) => h.id), ['a', 'b', 'c']);

      expect(n.toggle(hotel('b')), isTrue);
      expect(container.read(compareProvider).map((h) => h.id), ['a', 'c']);
      expect(n.toggle(hotel('d')), isTrue);

      n.remove('a');
      expect(container.read(compareProvider).map((h) => h.id), ['c', 'd']);
      n.clear();
      expect(container.read(compareProvider), isEmpty);
    });
  });

  group('экраны', () {
    Future<void> open(
      WidgetTester tester, {
      AppVariant variant = AppVariant.v2,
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
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TravelApp(),
        ),
      );
      appRouter.go(Routes.results);
      await tester.pumpAndSettle();
    }

    Future<void> mark(WidgetTester tester, Hotel h) async {
      final box = find.byKey(Key('compare_${h.id}'));
      await tester.ensureVisible(box);
      await tester.pumpAndSettle();
      await tester.tap(box);
      await tester.pumpAndSettle();
    }

    testWidgets('v1: флажка «Сравнить» и панели нет', (tester) async {
      await open(tester, variant: AppVariant.v1);
      expect(find.byKey(Key('compare_${hotelsCatalog[0].id}')), findsNothing);
      expect(find.byKey(const Key('compare_bar')), findsNothing);
    });

    testWidgets('v2: от одного отеля до таблицы и обратно', (tester) async {
      await open(tester);
      final a = hotelsCatalog[0];
      final b = hotelsCatalog[1];
      expect(find.byKey(const Key('compare_bar')), findsNothing);

      await mark(tester, a);
      expect(find.text('Выберите ещё один отель'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('compare_open')))
            .onPressed,
        isNull,
      );

      await mark(tester, b);
      expect(find.text('Выберите ещё один отель'), findsNothing);
      expect(find.text('Сравнить · 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('compare_open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare_table')), findsOneWidget);
      expect(find.text(a.name), findsOneWidget);
      expect(find.text(b.name), findsOneWidget);

      // «Назад» возвращает на выдачу, выбор сохранён.
      await tester.tap(find.byKey(const Key('compare_back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare_table')), findsNothing);
      expect(find.text('Сравнить · 2'), findsOneWidget);
    });

    testWidgets('v2: убрали колонку, осталась одна, назад на выдачу', (
      tester,
    ) async {
      await open(tester);
      await mark(tester, hotelsCatalog[0]);
      await mark(tester, hotelsCatalog[1]);
      await tester.tap(find.byKey(const Key('compare_open')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(Key('compare_remove_${hotelsCatalog[1].id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare_table')), findsNothing);
      expect(find.text('Выберите ещё один отель'), findsOneWidget);
    });

    testWidgets('v2: «Выбрать» открывает карточку отеля', (tester) async {
      await open(tester);
      await mark(tester, hotelsCatalog[0]);
      await mark(tester, hotelsCatalog[1]);
      await tester.tap(find.byKey(const Key('compare_open')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(Key('compare_choose_${hotelsCatalog[1].id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare_table')), findsNothing);
      expect(find.byKey(const Key('hotel_back')), findsOneWidget);
    });

    testWidgets('v2: четвёртый отель не добавляется, показывается подсказка', (
      tester,
    ) async {
      await open(tester);
      for (var i = 0; i < 3; i++) {
        await mark(tester, hotelsCatalog[i]);
      }
      expect(find.text('Сравнить · 3'), findsOneWidget);

      await mark(tester, hotelsCatalog[3]);
      expect(find.text('Сравнить · 3'), findsOneWidget);
      expect(find.byKey(const Key('compare_limit')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('compare_clear')));
      await tester.tap(find.byKey(const Key('compare_clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compare_bar')), findsNothing);
    });
  });
}
