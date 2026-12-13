import '../../core/format/formatters.dart';
import '../../data/models/hotel.dart';

/// Строка таблицы сравнения: подпись, значение для каждого отеля и номера
/// колонок с лучшим значением.
class CompareRow {
  const CompareRow(this.label, this.values, this.best);

  final String label;
  final List<String> values;

  /// Лучшее значение подсвечивается. Пусто, если у всех отелей одно и то же:
  /// выделять тогда нечего.
  final Set<int> best;
}

String _decimal(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Колонки с экстремальным значением [key]: наименьшим, если [lowest],
/// иначе наибольшим. Если значение у всех одинаково, лучшего нет.
Set<int> _best<T extends Comparable<T>>(
  List<Hotel> hotels,
  T Function(Hotel) key, {
  required bool lowest,
}) {
  final keys = [for (final h in hotels) key(h)];
  if (keys.every((k) => k.compareTo(keys.first) == 0)) return const {};
  final target = keys.reduce(
    (a, b) => (lowest ? a.compareTo(b) <= 0 : a.compareTo(b) >= 0) ? a : b,
  );
  return {
    for (var i = 0; i < keys.length; i++)
      if (keys[i].compareTo(target) == 0) i,
  };
}

/// Строки таблицы для 2–3 отелей. Цена считается за весь срок проживания,
/// как на карточках выдачи.
List<CompareRow> compareRows(List<Hotel> hotels, int nights) {
  String yesNo(bool v) => v ? 'да' : 'нет';
  Set<int> bestBool(bool Function(Hotel) has) =>
      _best<num>(hotels, (h) => has(h) ? 1 : 0, lowest: false);

  return [
    CompareRow(
      'Цена за ${formatNights(nights)}',
      [for (final h in hotels) formatPrice(h.price * nights)],
      _best<num>(hotels, (h) => h.price, lowest: true),
    ),
    CompareRow(
      'Рейтинг',
      [for (final h in hotels) _decimal(h.rating)],
      _best<num>(hotels, (h) => h.rating, lowest: false),
    ),
    CompareRow(
      'До центра',
      [for (final h in hotels) '${_decimal(h.distanceKm)} км'],
      _best<num>(hotels, (h) => h.distanceKm, lowest: true),
    ),
    CompareRow(
      'Звёзды',
      [for (final h in hotels) h.stars == 0 ? 'нет' : '${h.stars}'],
      _best<num>(hotels, (h) => h.stars, lowest: false),
    ),
    CompareRow(
      'Питание',
      [
        for (final h in hotels)
          h.meal == MealPlan.none ? 'нет' : h.meal.label.toLowerCase(),
      ],
      _best<num>(hotels, (h) => h.meal.index, lowest: false),
    ),
    CompareRow(
      'Бесплатная отмена',
      [for (final h in hotels) yesNo(h.freeCancellation)],
      bestBool((h) => h.freeCancellation),
    ),
    CompareRow('Wi-Fi', [
      for (final h in hotels) yesNo(h.wifi),
    ], bestBool((h) => h.wifi)),
    CompareRow('Парковка', [
      for (final h in hotels) h.parking ? 'есть' : 'нет',
    ], bestBool((h) => h.parking)),
  ];
}
