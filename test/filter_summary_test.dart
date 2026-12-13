import 'package:flutter_test/flutter_test.dart';
import 'package:travel_lab/core/format/formatters.dart';
import 'package:travel_lab/data/hotels_catalog.dart';
import 'package:travel_lab/data/models/hotel.dart';
import 'package:travel_lab/features/results/filter_summary.dart';
import 'package:travel_lab/features/results/results_state.dart';
import 'package:travel_lab/features/search/search_params.dart';

void main() {
  const params = SearchParams();

  group('activeFilters', () {
    test('без фильтров пусто', () {
      expect(activeFilters(const HotelFilters()), isEmpty);
    });

    test('каждое условие отдельным пунктом, звёзды по одной', () {
      final list = activeFilters(
        const HotelFilters(
          priceMax: 3000,
          freeCancellation: true,
          stars: {5, 4},
          parking: true,
        ),
      );
      expect(list.map((a) => a.key), [
        'price',
        'free_cancel',
        'stars_4',
        'stars_5',
        'parking',
      ]);
      expect(list.first.label, 'до ${formatPrice(3000)}');
      expect(list[2].label, '4 звезды');
      expect(list[3].label, '5 звёзд');
    });

    test('снятие одного условия не трогает остальные', () {
      const f = HotelFilters(
        priceMax: 3000,
        freeCancellation: true,
        stars: {4, 5},
      );
      final stars4 = activeFilters(f).firstWhere((a) => a.key == 'stars_4');
      final next = stars4.remove(f);
      expect(next.stars, {5});
      expect(next.priceMax, 3000);
      expect(next.freeCancellation, isTrue);

      final price = activeFilters(f).firstWhere((a) => a.key == 'price');
      expect(price.remove(f).hasPrice, isFalse);
    });

    test('после снятия всех условий фильтры пусты', () {
      var f = const HotelFilters(
        priceMin: 1000,
        anyDiscount: true,
        types: {'Хостел'},
        meals: {MealPlan.breakfast},
        breakfast: true,
        freeCancellation: true,
        minRating: 4.5,
        stars: {3},
        wifi: true,
        parking: true,
      );
      for (final a in activeFilters(f)) {
        f = a.remove(f);
      }
      expect(f.isEmpty, isTrue);
    });
  });

  group('bestRelaxation', () {
    test('нет включённых условий — подсказки нет', () {
      expect(
        bestRelaxation(
          hotelsCatalog,
          params,
          const HotelFilters(),
          SortOrder.popular,
        ),
        isNull,
      );
    });

    test('предлагает условие, после снятия которого найдётся больше всего', () {
      // 5 звёзд и дешевле 1 000 ₽ вместе не находят ничего.
      const f = HotelFilters(stars: {5}, priceMax: 1000);
      expect(applyResults(hotelsCatalog, params, f, SortOrder.popular), isEmpty);

      final best = bestRelaxation(hotelsCatalog, params, f, SortOrder.popular)!;
      final without = {
        for (final a in activeFilters(f))
          a.key: applyResults(
            hotelsCatalog,
            params,
            a.remove(f),
            SortOrder.popular,
          ).length,
      };
      expect(best.found, without.values.reduce((a, b) => a > b ? a : b));
      expect(best.found, greaterThan(0));
      expect(without[best.filter.key], best.found);
    });

    test('если ни одно снятие по отдельности не помогает — подсказки нет', () {
      // Диапазон цены, в котором нет ни одного отеля, и пустой набор типов
      // не пересекаются: снятие любого условия вернёт отели только если
      // оно единственная причина. Здесь причина одна — цена.
      const f = HotelFilters(priceMin: 59000);
      final best = bestRelaxation(hotelsCatalog, params, f, SortOrder.popular);
      expect(best?.filter.key, 'price');

      // Два независимых тупика: после снятия одного второй всё равно пуст.
      const g = HotelFilters(priceMin: 59000, types: {'Нет такого типа'});
      expect(bestRelaxation(hotelsCatalog, params, g, SortOrder.popular), isNull);
    });
  });
}
