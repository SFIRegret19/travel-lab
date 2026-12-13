import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

String? _lastLocation;
DateTime? _lastAt;

/// v2: `push`, который не срабатывает дважды подряд на один и тот же адрес.
/// Быстрый второй тап по карточке не откроет отель ещё раз (иначе один «назад»
/// показывает ту же карточку снова). Окно короткое: осознанный повторный
/// переход через полсекунды проходит.
void pushOnce(BuildContext context, String location) {
  final now = DateTime.now();
  final at = _lastAt;
  if (location == _lastLocation &&
      at != null &&
      now.difference(at) < const Duration(milliseconds: 500)) {
    return;
  }
  _lastLocation = location;
  _lastAt = now;
  context.push(location);
}
