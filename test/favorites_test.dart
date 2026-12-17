import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_lab/app.dart';
import 'package:travel_lab/core/router/app_router.dart';
import 'package:travel_lab/core/router/routes.dart';
import 'package:travel_lab/core/time/today_provider.dart';
import 'package:travel_lab/core/variant.dart';
import 'package:travel_lab/features/compare/compare_state.dart';
import 'package:travel_lab/features/favorites/favorites_state.dart';

import 'test_helpers.dart';

/// Сердечко отеля. v1: лист «Куда сохранить?» с папкой «Сравнить», как в
/// оригинале. v2: отель сразу в избранном, раздел «Отели» (ДЗ4, улучшение 1).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('GolosText')
      ..addFont(rootBundle.load('assets/fonts/GolosText.ttf'));
    await loader.load();
  });

  Future<ProviderContainer> open(
    WidgetTester tester, {
    required AppVariant variant,
    String location = Routes.results,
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
      UncontrolledProviderScope(container: container, child: const TravelApp()),
    );
    appRouter.go(location);
    await tester.pumpAndSettle();
    return container;
  }

  Finder firstHeart() => find
      .byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('fav_'),
      )
      .first;

  testWidgets('v1: сердечко открывает лист «Куда сохранить?», «Сравнить» — '
      'просто папка', (tester) async {
    final container = await open(tester, variant: AppVariant.v1);

    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save_to_sheet')), findsOneWidget);
    expect(find.text('Куда сохранить?'), findsOneWidget);
    expect(find.text('Создать список'), findsOneWidget);
    expect(find.text('Пока ничего нет'), findsOneWidget);
    expect(container.read(favoritesProvider), isEmpty);

    await tester.tap(find.byKey(const Key('save_list_compare')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save_to_sheet')), findsNothing);
    expect(container.read(favoritesProvider), hasLength(1));
    expect(find.text('Сохранено в Сравнить'), findsOneWidget);

    // «Изменить список» открывает тот же лист: в папке 1 вариант, отметка.
    await tester.tap(find.text('Изменить список'));
    await tester.pumpAndSettle();
    expect(find.text('1 вариант жилья'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.tap(find.byKey(const Key('save_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save_to_sheet')), findsNothing);
  });

  testWidgets('v1: сердечко у сохранённого убирает отель, «Отменить» '
      'возвращает', (tester) async {
    final container = await open(tester, variant: AppVariant.v1);
    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_list_compare')));
    await tester.pumpAndSettle();

    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save_to_sheet')), findsNothing);
    expect(container.read(favoritesProvider), isEmpty);
    expect(find.text('Удалено из Сравнить'), findsOneWidget);

    await tester.tap(find.text('Отменить'));
    await tester.pumpAndSettle();
    expect(container.read(favoritesProvider), hasLength(1));
  });

  testWidgets('уведомление «Удалено из Сравнить» исчезает само', (
    tester,
  ) async {
    await open(tester, variant: AppVariant.v1);
    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_list_compare')));
    await tester.pumpAndSettle();
    await tester.tap(firstHeart());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Удалено из Сравнить'), findsOneWidget);

    // Таймер снекбара стартует, когда доехала анимация появления.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Удалено из Сравнить'), findsNothing);
  });

  testWidgets('v2: на карточке избранного есть «Сравнить», выбор общий', (
    tester,
  ) async {
    final container = await open(tester, variant: AppVariant.v2);
    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    final id = container.read(favoritesProvider).keys.single;

    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compare_bar')), findsNothing);
    await tester.tap(find.byKey(Key('fav_compare_$id')));
    await tester.pumpAndSettle();
    expect(find.text('Сравнить · 1'), findsOneWidget);
    expect(find.text('Выберите ещё один отель'), findsOneWidget);
  });

  testWidgets('v2: на карточке отеля есть «Сравнить», в v1 её нет', (
    tester,
  ) async {
    final container = await open(
      tester,
      variant: AppVariant.v2,
      location: Routes.hotelPath('3'),
    );
    await tester.tap(find.byKey(const Key('hotel_compare')));
    await tester.pumpAndSettle();
    expect(container.read(compareProvider).map((h) => h.id), ['3']);
    expect(find.byIcon(Icons.check_box_rounded), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotel_compare')));
    await tester.pumpAndSettle();
    expect(container.read(compareProvider), isEmpty);
  });

  testWidgets('v1: на карточке отеля кнопки «Сравнить» нет', (tester) async {
    await open(tester, variant: AppVariant.v1, location: Routes.hotelPath('3'));
    expect(find.byKey(const Key('hotel_select')), findsOneWidget);
    expect(find.byKey(const Key('hotel_compare')), findsNothing);
  });

  testWidgets('v1: сердечко на главном ведёт в «Мои места» и «Сравнить»', (
    tester,
  ) async {
    final container = await open(tester, variant: AppVariant.v1);
    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_list_compare')));
    await tester.pumpAndSettle();
    final id = container.read(favoritesProvider).keys.single;

    appRouter.go(Routes.home);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_favorites')));
    await tester.pumpAndSettle();
    expect(find.text('Мои места'), findsOneWidget);
    expect(find.text('Создать список'), findsOneWidget);
    expect(find.text('1 вариант жилья'), findsOneWidget);

    await tester.tap(find.byKey(const Key('places_compare')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compare_list')), findsOneWidget);
    expect(find.byKey(Key('fav_card_$id')), findsOneWidget);
  });

  testWidgets('v1: «Мои места» без сохранённых: «Пока ничего нет»', (
    tester,
  ) async {
    await open(tester, variant: AppVariant.v1, location: Routes.home);
    await tester.tap(find.byKey(const Key('home_favorites')));
    await tester.pumpAndSettle();
    expect(find.text('Мои места'), findsOneWidget);
    expect(find.text('Пока ничего нет'), findsOneWidget);
    expect(find.text('Избранное'), findsNothing);
  });

  testWidgets('v2: сердечко сразу кладёт отель в избранное, раздел «Отели»', (
    tester,
  ) async {
    final container = await open(tester, variant: AppVariant.v2);

    await tester.tap(firstHeart());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save_to_sheet')), findsNothing);
    expect(container.read(favoritesProvider), hasLength(1));
    expect(find.text('Добавлено в избранное · Отели'), findsOneWidget);

    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    expect(find.text('Избранное'), findsOneWidget);
    expect(find.text('Отели · 1'), findsOneWidget);
    expect(find.byKey(const Key('fav_hotels_list')), findsOneWidget);

    await tester.tap(find.byKey(const Key('fav_tab_flights')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fav_empty_flights')), findsOneWidget);
    await tester.tap(find.byKey(const Key('fav_tab_trains')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fav_empty_trains')), findsOneWidget);

    await tester.tap(find.byKey(const Key('fav_tab_hotels')));
    await tester.pumpAndSettle();
    final id = container.read(favoritesProvider).keys.single;
    await tester.tap(find.byKey(Key('fav_remove_$id')));
    await tester.pumpAndSettle();
    expect(container.read(favoritesProvider), isEmpty);
    expect(find.byKey(const Key('fav_empty_hotels')), findsOneWidget);
  });

  testWidgets('v2: сердечко на главном открывает избранное', (tester) async {
    await open(tester, variant: AppVariant.v2, location: Routes.home);
    await tester.tap(find.byKey(const Key('home_favorites')));
    await tester.pumpAndSettle();
    expect(find.text('Избранное'), findsOneWidget);
    expect(find.byKey(const Key('fav_empty_hotels')), findsOneWidget);
  });
}
