import 'package:flutter/material.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../checkout_pricing.dart';

const _shape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
);

/// Модалка «Похоже, цена изменилась». Закрывается только кнопкой «Отлично»
/// или системной кнопкой «назад».
///
/// [v2]: объясняет, откуда разница и что деньги не списаны. Если цена
/// выросла, вместо одной кнопки даёт выбор: принять новую цену или выбрать
/// другой номер. Возвращает false, если выбрали другой номер.
Future<bool> showPriceChangedSheet(
  BuildContext context, {
  required int oldPrice,
  required int newPrice,
  bool v2 = false,
}) async {
  final raised = newPrice > oldPrice;
  final text = v2
      ? (raised
            ? 'Отель обновил цену на этот тариф, пока вы заполняли форму. '
                  'Деньги не списаны: бронь появится только после оплаты.'
            : 'Отель обновил цену на этот тариф, пока вы выбирали номер. '
                  'Теперь она ниже, платить нужно меньше.')
      : (newPrice < oldPrice
            ? 'Такое иногда бывает, но у нас хорошая новость - цена '
                  'стала ниже. Сегодня, однозначно, ваш день!'
            : 'К сожалению, цена выросла. Проверьте новую сумму и '
                  'подтвердите оплату ещё раз.');
  final accepted = await showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    // Без isScrollControlled высота шторки ограничена 9/16 экрана, и на
    // телефоне кнопка уходила под системную панель навигации.
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: _shape,
    builder: (_) => PopScope(
      // При подорожании «назад» не выбирает за гостя: только две кнопки.
      canPop: !(v2 && raised),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Похоже, цена изменилась',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 20),
              Text(
                text,
                key: const Key('price_changed_text'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17),
              ),
              const SizedBox(height: 28),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _PriceTile(
                        title: 'Старая цена',
                        value: formatPrice(oldPrice),
                        titleColor: AppColors.textSecondary,
                        valueStyle: const TextStyle(
                          fontSize: 28,
                          color: AppColors.textSecondary,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PriceTile(
                        title: 'Новая цена',
                        value: formatPrice(newPrice),
                        titleColor: newPrice < oldPrice
                            ? AppColors.ratingGreen
                            : AppColors.textPrimary,
                        valueStyle: TextStyle(
                          fontSize: 28,
                          color: newPrice < oldPrice
                              ? AppColors.ratingGreen
                              : AppColors.textPrimary,
                        ),
                        badge:
                            '${newPrice < oldPrice ? '−' : '+'}'
                            '${formatPrice((oldPrice - newPrice).abs())}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Builder(
                builder: (context) => FilledButton(
                  key: const Key('price_changed_ok'),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(
                    v2 && raised
                        ? 'Принять цену ${formatPrice(newPrice)}'
                        : 'Отлично',
                  ),
                ),
              ),
              if (v2 && raised) ...[
                const SizedBox(height: 8),
                Builder(
                  builder: (context) => FilledButton.tonal(
                    key: const Key('price_changed_other'),
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Выбрать другой номер'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
  return accepted ?? true;
}

/// v2: номер забрал другой гость. Вместо диалога с одной кнопкой «К номерам»
/// два понятных выхода. Возвращает true для «Выбрать другой номер» и false для
/// «Найти другое жильё».
Future<bool> showOfferUnavailableSheet(BuildContext context) async {
  final another = await showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: _shape,
    builder: (sheet) => PopScope(
      canPop: false,
      child: _StatusSheet(
        key: const Key('offer_unavailable_sheet'),
        icon: Icons.event_busy_rounded,
        title: 'Номер уже забронирован',
        text:
            'Этот номер только что забронировал другой гость. Деньги не '
            'списаны, введённые данные сохранены.',
        actions: [
          FilledButton(
            key: const Key('offer_unavailable_other_room'),
            onPressed: () => Navigator.pop(sheet, true),
            child: const Text('Выбрать другой номер'),
          ),
          const SizedBox(height: 8),
          FilledButton.tonal(
            key: const Key('offer_unavailable_search'),
            onPressed: () => Navigator.pop(sheet, false),
            child: const Text('Найти другое жильё'),
          ),
        ],
      ),
    ),
  );
  return another ?? true;
}

/// v2: оплата не прошла из-за сети. Возвращает true, если нажали «Повторить»
/// (повтор уходит с тем же ключом, второй брони не будет).
///
/// [unsure]: ответ не пришёл уже после отправки, бронь могла создаться.
/// Тогда честно говорим, что не знаем, и предлагаем проверить, а не
/// утверждаем, что заказ не оформлен.
Future<bool> showNoConnectionSheet(
  BuildContext context, {
  required bool unsure,
}) async {
  final retry = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: _shape,
    builder: (sheet) => _StatusSheet(
      key: const Key('no_connection_sheet'),
      icon: Icons.wifi_off_rounded,
      title: unsure ? 'Не удалось проверить заказ' : 'Нет соединения',
      text: unsure
          ? 'Связь оборвалась, и мы не знаем, оформлен ли заказ. Проверьте '
                'ещё раз: второй заказ не создастся.'
          : 'Запрос не дошёл до сервера, заказ не оформлен. Проверьте '
                'интернет и повторите. Введённые данные сохранены.',
      actions: [
        FilledButton(
          key: const Key('no_connection_retry'),
          onPressed: () => Navigator.pop(sheet, true),
          child: Text(unsure ? 'Проверить ещё раз' : 'Повторить'),
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          key: const Key('no_connection_close'),
          onPressed: () => Navigator.pop(sheet, false),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
  return retry ?? false;
}

/// v2: «Проверяем заказ» на время повторного запроса. Закрыть шторку нельзя,
/// пока идёт проверка; возвращённая функция закрывает её сама.
VoidCallback showCheckingOrderSheet(BuildContext context) {
  BuildContext? sheetContext;
  showModalBottomSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: _shape,
    builder: (sheet) {
      sheetContext = sheet;
      return const PopScope(
        canPop: false,
        child: _StatusSheet(
          key: Key('checking_order_sheet'),
          title: 'Проверяем заказ',
          text:
              'Связь оборвалась после отправки. Узнаём, оформлен ли заказ. '
              'Не нажимайте «Оплатить» ещё раз: дубль не создастся.',
          progress: true,
        ),
      );
    },
  );
  return () {
    final sheet = sheetContext;
    if (sheet != null && sheet.mounted) Navigator.of(sheet).pop();
  };
}

class _StatusSheet extends StatelessWidget {
  const _StatusSheet({
    super.key,
    required this.title,
    required this.text,
    this.icon,
    this.progress = false,
    this.actions = const [],
  });

  final String title;
  final String text;
  final IconData? icon;
  final bool progress;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(18),
              ),
              child: progress
                  ? const Padding(
                      padding: EdgeInsets.all(15),
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppColors.accent,
                      ),
                    )
                  : Icon(icon, size: 28),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
              ),
            ),
            if (actions.isNotEmpty) ...[const SizedBox(height: 24), ...actions],
          ],
        ),
      ),
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({
    required this.title,
    required this.value,
    required this.titleColor,
    required this.valueStyle,
    this.badge,
  });

  final String title;
  final String value;
  final Color titleColor;
  final TextStyle valueStyle;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      constraints: const BoxConstraints(minHeight: 130),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 16, color: titleColor)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: valueStyle),
          ),
          if (badge != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.ratingGreen,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge!,
                style: const TextStyle(fontSize: 15, color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<String?> showPromoSheet(BuildContext context, {String initial = ''}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: _shape,
    builder: (_) => _PromoSheet(initial: initial),
  );
}

class _PromoSheet extends StatefulWidget {
  const _PromoSheet({required this.initial});

  final String initial;

  @override
  State<_PromoSheet> createState() => _PromoSheetState();
}

class _PromoSheetState extends State<_PromoSheet> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _apply() {
    final code = _controller.text.trim().toUpperCase();
    if (promoPercentFor(code) == null) {
      setState(() => _error = 'Промокод не найден');
      return;
    }
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Введите промокод',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 32),
              TextField(
                key: const Key('promo_field'),
                controller: _controller,
                autofocus: true,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) {
                  if (_controller.text.trim().isNotEmpty) _apply();
                },
                style: const TextStyle(fontSize: 30),
                decoration: InputDecoration(
                  hintText: 'Промокод',
                  hintStyle: const TextStyle(
                    fontSize: 30,
                    color: AppColors.textSecondary,
                  ),
                  errorText: _error,
                  border: InputBorder.none,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('promo_apply'),
                onPressed: _controller.text.trim().isEmpty ? null : _apply,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor: AppColors.background,
                  disabledForegroundColor: AppColors.textSecondary,
                ),
                child: const Text('Применить'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
