import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/hotel.dart';

/// Отели, отмеченные сердечком. В v1 это содержимое списка «Сравнить» из листа
/// «Куда сохранить?», в v2 раздел «Отели» в избранном. Хранится объект отеля, а
/// не id: выдача пересоздаётся при каждом поиске, а экрану избранного нужны
/// название, цена и рейтинг.
final favoritesProvider =
    NotifierProvider<FavoritesNotifier, Map<String, Hotel>>(
      FavoritesNotifier.new,
    );

class FavoritesNotifier extends Notifier<Map<String, Hotel>> {
  @override
  Map<String, Hotel> build() => const {};

  void toggle(Hotel hotel) {
    state = state.containsKey(hotel.id)
        ? ({...state}..remove(hotel.id))
        : {...state, hotel.id: hotel};
  }
}
