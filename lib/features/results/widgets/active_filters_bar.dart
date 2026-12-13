import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../filter_summary.dart';
import '../results_state.dart';

/// v2: включённые фильтры над списком. Каждое условие снимается крестиком,
/// «Сбросить всё» очищает все сразу, а счётчик показывает, что осталось.
class ActiveFiltersBar extends ConsumerWidget {
  const ActiveFiltersBar({super.key, required this.found});

  /// Сколько отелей подходит под текущие фильтры.
  final int found;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(filtersProvider);
    final active = activeFilters(filters);
    if (active.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(filtersProvider.notifier);

    return Column(
      key: const Key('active_filters'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            children: [
              for (final a in active)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InputChip(
                    key: Key('active_filter_${a.key}'),
                    label: Text(a.label),
                    onDeleted: () => notifier.apply(a.remove(filters)),
                    deleteIconColor: AppColors.textSecondary,
                    backgroundColor: AppColors.surfaceHigh,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  formatFoundVariants(found),
                  key: const Key('results_found'),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                key: const Key('active_reset_all'),
                onPressed: notifier.reset,
                child: const Text('Сбросить всё'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
