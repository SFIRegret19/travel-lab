import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/formatters.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/variant.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/hotel.dart';
import 'favorites_state.dart';

/// Нажатие на сердечко отеля (выдача и экран отеля).
///
/// v1 повторяет оригинал: у нового отеля лист «Куда сохранить?», где «Сравнить»
/// — просто папка, таблицы сравнения у неё нет; у сохранённого сердечко
/// убирает отель с уведомлением «Отменить». v2: отель сразу попадает в
/// избранное, раздел «Отели», и приложение говорит об этом.
void onHeartTap(BuildContext context, WidgetRef ref, Hotel hotel) {
  if (!ref.read(appVariantProvider).isV2) {
    if (ref.read(favoritesProvider).containsKey(hotel.id)) {
      ref.read(favoritesProvider.notifier).toggle(hotel);
      showAppToast(
        context,
        'Удалено из Сравнить',
        key: const Key('compare_removed_toast'),
        actionLabel: 'Отменить',
        onAction: () => ref.read(favoritesProvider.notifier).toggle(hotel),
      );
    } else {
      showSaveToSheet(context, hotel);
    }
    return;
  }
  final added = !ref.read(favoritesProvider).containsKey(hotel.id);
  ref.read(favoritesProvider.notifier).toggle(hotel);
  showAppToast(
    context,
    added ? 'Добавлено в избранное · Отели' : 'Убрано из избранного',
    key: const Key('favorite_toast'),
    icon: added ? Icons.favorite_rounded : Icons.favorite_border_rounded,
    actionLabel: added ? 'Открыть' : null,
    onAction: () => context.push(Routes.favorites),
  );
}

/// v1: лист «Куда сохранить?» как в оригинале.
Future<void> showSaveToSheet(BuildContext context, Hotel hotel) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SaveToSheet(hotel: hotel, parent: context),
  );
}

class _SaveToSheet extends ConsumerWidget {
  const _SaveToSheet({required this.hotel, required this.parent});

  final Hotel hotel;

  /// Экран под листом: уведомление показывается на нём, когда лист закрыт.
  final BuildContext parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(favoritesProvider);
    final inList = saved.containsKey(hotel.id);

    return SafeArea(
      child: Padding(
        key: const Key('save_to_sheet'),
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Куда сохранить?',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 28),
            const _ListRow(
              key: Key('save_list_create'),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.all(Radius.circular(26)),
              ),
              title: 'Создать список',
              subtitle: 'Жильё и места',
              child: Icon(Icons.add_rounded, size: 36),
            ),
            const SizedBox(height: 20),
            _ListRow(
              key: const Key('save_list_compare'),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(26)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF6C93C7), Color(0xFFE88D4B)],
                ),
              ),
              title: 'Сравнить',
              subtitle: saved.isEmpty
                  ? 'Пока ничего нет'
                  : formatLodgingCount(saved.length),
              onTap: () {
                ref.read(favoritesProvider.notifier).toggle(hotel);
                Navigator.pop(context);
                if (inList) return;
                showAppToast(
                  parent,
                  'Сохранено в Сравнить',
                  key: const Key('compare_saved_toast'),
                  actionLabel: 'Изменить список',
                  onAction: () => showSaveToSheet(parent, hotel),
                );
              },
              child: inList
                  ? const Icon(
                      Icons.check_circle_rounded,
                      size: 36,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 64,
              child: FilledButton(
                key: const Key('save_close'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.surfaceHigh,
                  foregroundColor: AppColors.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Закрыть'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    super.key,
    required this.decoration,
    required this.title,
    required this.subtitle,
    this.child,
    this.onTap,
  });

  final BoxDecoration decoration;
  final Widget? child;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(26),
      child: Row(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: decoration,
            alignment: Alignment.center,
            child: child,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 22)),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
