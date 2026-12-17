import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/mock/mock_settings.dart';

/// Гость уже увидел окно «цена изменилась»: список номеров показывает новые
/// цены, и на оформлении их не пересчитывают второй раз. Сбрасывается,
/// когда переключатель «Цена изменилась» на демо-панели выключают.
final priceNoticedProvider = NotifierProvider<PriceNoticed, bool>(
  PriceNoticed.new,
);

class PriceNoticed extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(mockSettingsProvider.select((s) => s.priceChanged));
    return false;
  }

  void mark() => state = true;
}
