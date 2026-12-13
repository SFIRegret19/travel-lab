import '../../core/format/formatters.dart';
import '../../data/models/hotel.dart';
import '../search/search_params.dart';
import 'results_state.dart';

/// Одно включённое условие фильтра: подпись для чипа и способ его снять.
class ActiveFilter {
  const ActiveFilter(this.key, this.label, this.remove);

  /// Стабильный ключ для тестов и виджетов.
  final String key;
  final String label;

  /// Те же фильтры без этого условия.
  final HotelFilters Function(HotelFilters) remove;
}

/// Все включённые условия по одному: так их видно списком и каждое можно
/// снять отдельно. Порядок совпадает с порядком секций шторки.
List<ActiveFilter> activeFilters(HotelFilters f) {
  return [
    if (f.hasPrice)
      ActiveFilter(
        'price',
        _priceLabel(f),
        (x) => x.copyWith(priceMin: 0, priceMax: priceCap),
      ),
    if (f.anyDiscount)
      ActiveFilter(
        'discount',
        'Все скидки',
        (x) => x.copyWith(anyDiscount: false),
      ),
    for (final t in f.types)
      ActiveFilter('type_$t', t, (x) => x.toggleType(t)),
    for (final m in f.meals)
      ActiveFilter('meal_${m.name}', m.label, (x) => x.toggleMeal(m)),
    if (f.breakfast)
      ActiveFilter(
        'breakfast',
        'С завтраком',
        (x) => x.copyWith(breakfast: false),
      ),
    if (f.freeCancellation)
      ActiveFilter(
        'free_cancel',
        'Бесплатная отмена',
        (x) => x.copyWith(freeCancellation: false),
      ),
    if (f.minRating > 0)
      ActiveFilter(
        'rating',
        'Рейтинг от ${f.minRating.toString().replaceAll('.', ',')}',
        (x) => x.copyWith(minRating: 0),
      ),
    for (final s in f.stars.toList()..sort())
      ActiveFilter(
        'stars_$s',
        '$s ${s == 1 ? 'звезда' : (s < 5 ? 'звезды' : 'звёзд')}',
        (x) => x.toggleStars(s),
      ),
    if (f.wifi)
      ActiveFilter('wifi', 'Wi-Fi', (x) => x.copyWith(wifi: false)),
    if (f.parking)
      ActiveFilter('parking', 'Парковка', (x) => x.copyWith(parking: false)),
  ];
}

String _priceLabel(HotelFilters f) {
  if (f.priceMin > 0 && f.priceMax < priceCap) {
    return '${formatPrice(f.priceMin)} – ${formatPrice(f.priceMax)}';
  }
  return f.priceMin > 0
      ? 'от ${formatPrice(f.priceMin)}'
      : 'до ${formatPrice(f.priceMax)}';
}

/// Условие, снятие которого вернёт больше всего отелей, и сколько их будет.
/// Null, если ничего не включено или ни одно снятие по отдельности не помогает.
({ActiveFilter filter, int found})? bestRelaxation(
  List<Hotel> catalog,
  SearchParams params,
  HotelFilters filters,
  SortOrder order,
) {
  ({ActiveFilter filter, int found})? best;
  for (final active in activeFilters(filters)) {
    final found = applyResults(
      catalog,
      params,
      active.remove(filters),
      order,
    ).length;
    if (found > 0 && (best == null || found > best.found)) {
      best = (filter: active, found: found);
    }
  }
  return best;
}
