import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/hotel.dart';

/// Сколько отелей можно сравнивать одновременно: больше трёх колонок на
/// экране телефона уже не читаются.
const compareLimit = 3;

/// Отели, отмеченные «Сравнить» на выдаче (v2). Хранит сами отели, а не id:
/// список выдачи сбрасывается при каждой загрузке, а таблице нужны данные.
///
/// Провайдер живёт, пока открыта выдача: ушли с неё, выбор забылся.
final compareProvider =
    NotifierProvider.autoDispose<CompareNotifier, List<Hotel>>(
      CompareNotifier.new,
    );

class CompareNotifier extends Notifier<List<Hotel>> {
  @override
  List<Hotel> build() => const [];

  bool contains(String id) => state.any((h) => h.id == id);

  /// Добавляет отель или убирает, если он уже выбран. Возвращает false, когда
  /// достигнут предел и отель не добавлен.
  bool toggle(Hotel hotel) {
    if (contains(hotel.id)) {
      remove(hotel.id);
      return true;
    }
    if (state.length >= compareLimit) return false;
    state = [...state, hotel];
    return true;
  }

  void remove(String id) {
    state = [
      for (final h in state)
        if (h.id != id) h,
    ];
  }

  void clear() => state = const [];
}
