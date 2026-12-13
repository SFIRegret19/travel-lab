import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/formatters.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_placeholder.dart';
import '../../data/models/hotel.dart';
import '../search/search_provider.dart';
import 'compare_rows.dart';
import 'compare_state.dart';

/// v2: таблица сравнения 2–3 отелей из выдачи. Данные берутся из уже
/// загруженного списка, новых запросов нет.
class CompareScreen extends ConsumerWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hotels = ref.watch(compareProvider);
    final params = ref.watch(searchProvider);

    // Убрали колонку и осталась одна: сравнивать не с чем, назад на выдачу.
    ref.listen(compareProvider, (_, next) {
      if (next.length < 2 && context.canPop()) context.pop();
    });
    if (hotels.length < 2) return const Scaffold();

    final rows = compareRows(hotels, params.nights);
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          key: const Key('compare_back'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Сравнение', style: TextStyle(fontSize: 18)),
            Text(
              '${params.displayCity} · '
              '${formatRangeShort(params.checkIn, params.checkOut)}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        key: const Key('compare_table'),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        children: [
          _Columns(hotels: hotels),
          for (final row in rows) _RowView(row: row),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              for (var i = 0; i < hotels.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: Key('compare_choose_${hotels[i].id}'),
                    onPressed: () =>
                        context.push(Routes.hotelPath(hotels[i].id)),
                    child: const Text('Выбрать'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Шапка таблицы: фото, название и крестик, который убирает колонку.
class _Columns extends ConsumerWidget {
  const _Columns({required this.hotels});

  final List<Hotel> hotels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < hotels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      SizedBox(
                        height: 72,
                        width: double.infinity,
                        child: PhotoPlaceholder(
                          hue: hotels[i].imageHue,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkResponse(
                          key: Key('compare_remove_${hotels[i].id}'),
                          onTap: () => ref
                              .read(compareProvider.notifier)
                              .remove(hotels[i].id),
                          radius: 18,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Color(0xB30C0C0E),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hotels[i].name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RowView extends StatelessWidget {
  const _RowView({required this.row});

  final CompareRow row;

  static const _bestColor = Color(0xFF173A22);
  static const _bestText = Color(0xFF8BE6A5);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            row.label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < row.values.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      key: Key('compare_cell_${row.label}_$i'),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: row.best.contains(i)
                            ? _bestColor
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        row.values[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: row.best.contains(i)
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: row.best.contains(i)
                              ? _bestText
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
