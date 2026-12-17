/// Промокоды демо-режима: код в верхнем регистре и скидка в процентах.
const promoCodes = {'LAB10': 10};

int? promoPercentFor(String code) => promoCodes[code.trim().toUpperCase()];

/// Цена на оформлении после «Похоже, цена изменилась»: на 5 % ниже той,
/// что была на экране номеров (1 089 → 1 035).
int priceAfterChange(int shown) => shown - (shown * 0.05).round();

/// Цена ночи, которую сервер держит после «Цена изменилась»: сначала −5 %, как
/// на оформлении, потом +4 %. 1 089 → 1 076. Её показывает и список номеров.
int priceAfterRaise(int perNight) {
  final lowered = priceAfterChange(perNight);
  return lowered + (lowered * 0.04).round();
}

/// Доплата за поздний выезд: цена ночи отеля плюс 10 %, округлённая до десятков.
int lateCheckoutPriceFor(int pricePerNight) =>
    (pricePerNight * 1.1 / 10).round() * 10;

/// Расчёт блока «Ваше бронирование». Все строки считаются разностями от
/// одной суммы, чтобы они сходились с «К оплате» до рубля.
class CheckoutPrice {
  const CheckoutPrice({
    required this.shownTotal,
    required this.discountPercent,
    this.lateCheckout = false,
    this.lateCheckoutPrice = 0,
    this.promoPercent = 0,
    this.surcharge = 0,
    this.repriced = true,
  });

  /// Сумма за весь срок, которую гость видел на экране номеров.
  final int shownTotal;

  final int? discountPercent;
  final bool lateCheckout;
  final int lateCheckoutPrice;
  final int promoPercent;

  /// Изменение суммы, о котором сообщил сервер (`PRICE_CHANGED`): новая сумма
  /// минус та, что насчитало приложение. Может быть отрицательным.
  final int surcharge;

  /// Цена на оформлении пересчитана относительно экрана номеров (−5 %). Без
  /// пересчёта сумма равна той, что гость видел на экране номеров.
  final bool repriced;

  int get current => repriced ? priceAfterChange(shownTotal) : shownTotal;

  /// Строка «N ночей»: цена до скидки тарифа.
  int get gross {
    final p = discountPercent;
    return p == null ? current : (current / (1 - p / 100)).round();
  }

  int get discount => gross - current;
  int get promo => (current * promoPercent / 100).round();
  int get late => lateCheckout ? lateCheckoutPrice : 0;

  int get total => gross - discount - promo + late + surcharge;

  /// Первый платёж при оплате частями: сумма на 4, с округлением вверх.
  int get splitPart => (total / 4).ceil();
}
