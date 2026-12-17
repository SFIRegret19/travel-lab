import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_lab/api/api_exception.dart';
import 'package:travel_lab/api/api_providers.dart';
import 'package:travel_lab/api/mock/mock_settings.dart';
import 'package:travel_lab/app.dart';
import 'package:travel_lab/core/format/formatters.dart';
import 'package:travel_lab/core/router/app_router.dart';
import 'package:travel_lab/core/router/routes.dart';
import 'package:travel_lab/core/time/today_provider.dart';
import 'package:travel_lab/core/variant.dart';
import 'package:travel_lab/data/hotel_details.dart';
import 'package:travel_lab/data/hotel_rooms.dart';
import 'package:travel_lab/data/hotels_catalog.dart';
import 'package:travel_lab/data/models/booking.dart';
import 'package:travel_lab/features/checkout/checkout_pricing.dart';
import 'package:travel_lab/features/checkout/price_notice.dart';
import 'package:travel_lab/features/search/search_params.dart';
import 'package:travel_lab/features/rooms/booking_selection.dart';
import 'package:travel_lab/features/rooms/rooms_state.dart';

import 'test_helpers.dart';

/// Ошибки сети при оплате в версиях v1 и v2 (ДЗ4, улучшение 2).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('GolosText')
      ..addFont(rootBundle.load('assets/fonts/GolosText.ttf'));
    await loader.load();
  });

  Future<ProviderContainer> openCheckout(
    WidgetTester tester, {
    required AppVariant variant,
    required MockSettings settings,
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
    container.read(mockSettingsProvider.notifier).update((_) => settings);
    final hotel = hotelsCatalog.firstWhere((h) => h.id == '3');
    final room = roomsFor(hotel).first;
    container
        .read(bookingSelectionProvider.notifier)
        .select(
          BookingSelection(
            hotel: hotel,
            details: detailsFor(hotel),
            room: room,
            offer: room.offers[0],
          ),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const TravelApp()),
    );
    appRouter.go(Routes.checkout);
    await tester.pumpAndSettle();
    if (settings.priceChanged) {
      await tester.tap(find.byKey(const Key('price_changed_ok')));
      await tester.pumpAndSettle();
    }
    return container;
  }

  Future<void> pay(WidgetTester tester) async {
    final finder = find.byKey(const Key('checkout_pay'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  const lost = MockSettings(latency: Duration.zero, lostResponse: true);
  const offline = MockSettings(latency: Duration.zero, offline: true);

  test('потерянный ответ отличается от обрыва до отправки', () async {
    final container = ProviderContainer(overrides: [instantMockApi]);
    addTearDown(container.dispose);
    container.read(mockSettingsProvider.notifier).update((_) => lost);
    final api = container.read(travelApiProvider);
    final hotel = hotelsCatalog.firstWhere((h) => h.id == '3');
    final room = roomsFor(hotel).first;
    final request = BookingRequest(
      hotelId: hotel.id,
      roomId: room.id,
      offerId: room.offers[0].id,
      checkIn: DateTime(2026, 10, 26),
      checkOut: DateTime(2026, 10, 27),
      adults: 1,
      children: 0,
      guests: const [BookingGuest(lastName: 'Иванов', firstName: 'Иван')],
      email: 'ivan@example.com',
      phone: '+7 900 123-45-67',
      lateCheckout: false,
      payMode: PayMode.full,
      payMethod: 'card',
      expectedTotal: 1089,
    );

    await expectLater(
      api.createBooking(request, idempotencyKey: 'k1'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.isNetwork, 'isNetwork', isTrue)
            .having((e) => e.maybeDelivered, 'maybeDelivered', isTrue),
      ),
    );
    // Повтор с тем же ключом возвращает созданную бронь, а не новую.
    final first = await api.createBooking(request, idempotencyKey: 'k1');
    final again = await api.createBooking(request, idempotencyKey: 'k1');
    expect(again.id, first.id);

    container.read(mockSettingsProvider.notifier).update((_) => offline);
    await expectLater(
      api.createBooking(request, idempotencyKey: 'k2'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.maybeDelivered,
          'maybeDelivered',
          isFalse,
        ),
      ),
    );
  });

  test(
    'нет настоящей сети: ошибку получает любой запрос, не только оплата',
    () async {
      final container = ProviderContainer(
        overrides: [
          instantMockApi,
          networkProbeProvider.overrideWithValue(() async => false),
        ],
      );
      addTearDown(container.dispose);
      await expectLater(
        container
            .read(travelApiProvider)
            .searchHotels(const SearchParams(city: 'Москва')),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isNetwork, 'isNetwork', isTrue)
              .having((e) => e.maybeDelivered, 'maybeDelivered', isFalse),
        ),
      );
    },
  );

  testWidgets('v2: ошибка сервера 500 показана уведомлением в общем стиле', (
    tester,
  ) async {
    await openCheckout(
      tester,
      variant: AppVariant.v2,
      settings: const MockSettings(latency: Duration.zero, serverError: true),
    );
    await pay(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('checkout_error')), findsOneWidget);
    expect(find.text('Сервис недоступен. Заказ не оформлен'), findsOneWidget);
    expect(find.text('Повторить'), findsOneWidget);
  });

  group('v1', () {
    testWidgets(
      'ответ потерян: пишет «Заказ не оформлен», хотя бронь создана',
      (tester) async {
        await openCheckout(tester, variant: AppVariant.v1, settings: lost);
        await pay(tester);
        await tester.pumpAndSettle();
        expect(find.text('Нет соединения. Заказ не оформлен'), findsOneWidget);
        expect(find.byKey(const Key('no_connection_sheet')), findsNothing);

        // Повтор безопасен благодаря ключу: приходит та же, первая бронь.
        await tester.tap(find.text('Повторить'));
        await tester.pumpAndSettle();
        expect(find.text('Заказ TL-482916'), findsOneWidget);
      },
    );
  });

  group('v2', () {
    testWidgets(
      'нет сети: шторка «Нет соединения», форма цела, повтор работает',
      (tester) async {
        final container = await openCheckout(
          tester,
          variant: AppVariant.v2,
          settings: offline,
        );
        await pay(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('no_connection_sheet')), findsOneWidget);
        expect(find.text('Нет соединения'), findsOneWidget);
        expect(find.text('Повторить'), findsOneWidget);
        expect(find.text('Нет соединения. Заказ не оформлен'), findsNothing);

        // «Закрыть» возвращает к форме, данные на месте.
        await tester.tap(find.byKey(const Key('no_connection_close')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('no_connection_sheet')), findsNothing);
        expect(find.text('Иванов'), findsOneWidget);

        await pay(tester);
        await tester.pumpAndSettle();
        container
            .read(mockSettingsProvider.notifier)
            .update((s) => s.copyWith(offline: false));
        await tester.tap(find.byKey(const Key('no_connection_retry')));
        await tester.pumpAndSettle();
        expect(find.text('Бронирование подтверждено'), findsOneWidget);
        expect(find.text('Заказ TL-482916'), findsOneWidget);
      },
    );

    testWidgets(
      'ответ потерян: «Проверяем заказ», потом подтверждение той же брони',
      (tester) async {
        await openCheckout(tester, variant: AppVariant.v2, settings: lost);
        await pay(tester);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const Key('checking_order_sheet')), findsOneWidget);
        expect(find.text('Проверяем заказ'), findsOneWidget);
        // Пока идёт проверка, шторку закрыть нельзя.
        await tester.tapAt(const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('checking_order_sheet')), findsOneWidget);

        await tester.pumpAndSettle();
        expect(find.byKey(const Key('checking_order_sheet')), findsNothing);
        expect(find.text('Бронирование подтверждено'), findsOneWidget);
        expect(find.text('Заказ TL-482916'), findsOneWidget);
      },
    );

    testWidgets(
      'проверка не удалась: честно «не знаем», повтор находит бронь',
      (tester) async {
        final container = await openCheckout(
          tester,
          variant: AppVariant.v2,
          settings: lost,
        );
        await pay(tester);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const Key('checking_order_sheet')), findsOneWidget);
        // Связь пропала и на время проверки.
        container
            .read(mockSettingsProvider.notifier)
            .update((s) => s.copyWith(offline: true));
        await tester.pumpAndSettle();

        expect(find.text('Не удалось проверить заказ'), findsOneWidget);
        expect(find.text('Проверить ещё раз'), findsOneWidget);
        expect(find.textContaining('заказ не оформлен'), findsNothing);

        container
            .read(mockSettingsProvider.notifier)
            .update((s) => s.copyWith(offline: false));
        await tester.tap(find.byKey(const Key('no_connection_retry')));
        await tester.pumpAndSettle();
        expect(find.text('Бронирование подтверждено'), findsOneWidget);
        expect(find.text('Заказ TL-482916'), findsOneWidget);
      },
    );
  });

  group('цена и «раскуплен» (ДЗ4, проблема 5 и шторка 409)', () {
    const raised = MockSettings(latency: Duration.zero, priceChanged: true);
    const soldOut = MockSettings(latency: Duration.zero, soldOut: true);

    testWidgets('v1: подорожание с одной кнопкой «Отлично»', (tester) async {
      await openCheckout(tester, variant: AppVariant.v1, settings: raised);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price_changed_ok')), findsOneWidget);
      expect(find.byKey(const Key('price_changed_other')), findsNothing);
      expect(find.text('Отлично'), findsOneWidget);
    });

    testWidgets('v2: подорожание объяснено, есть выбор, цена принимается', (
      tester,
    ) async {
      await openCheckout(tester, variant: AppVariant.v2, settings: raised);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Деньги не списаны'), findsOneWidget);
      expect(find.byKey(const Key('price_changed_other')), findsOneWidget);
      expect(find.text('Принять цену ${formatPrice(1076)}'), findsOneWidget);

      await tester.tap(find.byKey(const Key('price_changed_ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price_changed_other')), findsNothing);
      expect(find.byKey(const Key('summary_surcharge')), findsOneWidget);
    });

    testWidgets('v2: «Выбрать другой номер» не принимает новую цену', (
      tester,
    ) async {
      await openCheckout(tester, variant: AppVariant.v2, settings: raised);
      await pay(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('price_changed_other')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price_changed_other')), findsNothing);
      expect(find.byKey(const Key('summary_surcharge')), findsNothing);
    });

    testWidgets('v2: после «Выбрать другой номер» в списке новая цена, '
        'окно помечено увиденным', (tester) async {
      final container = await openCheckout(
        tester,
        variant: AppVariant.v2,
        settings: raised,
      );
      final base = roomsFor(hotelsCatalog.firstWhere((h) => h.id == '3'))
          .first
          .offers
          .first
          .price;
      await pay(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('price_changed_other')));
      await tester.pumpAndSettle();

      // Внутри testWidgets Future не завершится без pump: ждём через часы теста.
      container.listen(roomsProvider('3'), (_, _) {});
      await tester.pump(const Duration(seconds: 1));
      final rooms = container.read(roomsProvider('3')).requireValue;
      expect(rooms.first.offers.first.price, priceAfterRaise(base));
      expect(container.read(priceNoticedProvider), isTrue);
    });

    testWidgets('v1: «раскуплен» остаётся диалогом с «К номерам»', (
      tester,
    ) async {
      await openCheckout(tester, variant: AppVariant.v1, settings: soldOut);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offer_unavailable_dialog')), findsOneWidget);
      expect(find.byKey(const Key('offer_unavailable_sheet')), findsNothing);
    });

    testWidgets('v2: «раскуплен» шторкой с двумя выходами', (tester) async {
      await openCheckout(tester, variant: AppVariant.v2, settings: soldOut);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offer_unavailable_sheet')), findsOneWidget);
      expect(find.text('Выбрать другой номер'), findsOneWidget);
      expect(find.text('Найти другое жильё'), findsOneWidget);
      expect(find.byKey(const Key('offer_unavailable_dialog')), findsNothing);

      await tester.tap(find.byKey(const Key('offer_unavailable_search')));
      await tester.pumpAndSettle();
      // «Найти другое жильё» ведёт на выдачу.
      expect(find.byKey(const Key('checkout_pay')), findsNothing);
      expect(find.byKey(const Key('chip_filters')), findsOneWidget);
    });
  });
}
