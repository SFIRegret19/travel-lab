import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/formatters.dart';
import '../../core/router/push_once.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/variant.dart';
import '../../core/widgets/error_state.dart';
import '../../data/models/hotel.dart';
import '../compare/compare_state.dart';
import '../search/search_provider.dart';
import 'filter_summary.dart';
import 'results_state.dart';
import 'widgets/active_filters_bar.dart';
import 'widgets/filter_chips_bar.dart';
import 'widgets/hotel_result_card.dart';
import 'widgets/map_banner.dart';
import 'widgets/price_info_sheet.dart';
import 'widgets/results_loading.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key, this.fromSearch = false});

  /// Экран открыт из формы поиска: строка поиска в шапке возвращает назад.
  /// Иначе (например, с главного) она открывает форму в режиме правки.
  final bool fromSearch;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  String _fact = randomLoadingFact();

  void _toggleCompare(Hotel hotel) {
    final added = ref.read(compareProvider.notifier).toggle(hotel);
    if (added) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          key: Key('compare_limit'),
          content: Text('Можно сравнить не больше трёх отелей'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    // На каждую новую загрузку (первый вход, правка поиска, «Повторить»)
    // выбираем новый случайный факт.
    ref.listen(searchResultsProvider, (prev, next) {
      if (next.isLoading && !(prev?.isLoading ?? false)) {
        setState(() => _fact = randomLoadingFact());
      }
    });

    final isV2 = ref.watch(appVariantProvider).isV2;
    // Новый поиск: отмеченные отели могли выпасть из выдачи.
    ref.listen(searchProvider, (_, _) {
      if (isV2) ref.read(compareProvider.notifier).clear();
    });
    final compare = isV2 ? ref.watch(compareProvider) : const <Hotel>[];
    final params = ref.watch(searchProvider);
    final results = ref.watch(searchResultsProvider);
    final loading = results.isLoading;
    final error = !loading && results.hasError ? results.error : null;
    final hotels = ref.watch(resultsProvider);
    final favorites = ref.watch(favoritesProvider);
    final city = params.city ?? 'Везде';
    final fromSearch = widget.fromSearch;

    return Scaffold(
      bottomNavigationBar: compare.isEmpty
          ? null
          : _CompareBar(
              count: compare.length,
              onOpen: () => context.push(Routes.compare),
              onClear: ref.read(compareProvider.notifier).clear,
            ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 72,
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            shape: loading || error != null
                ? null
                : const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
            leading: IconButton(
              key: const Key('results_back'),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.pop(),
            ),
            title: _SearchPill(
              city: city,
              dates: formatRangeShort(params.checkIn, params.checkOut),
              guests: params.guests,
              onTap: () => fromSearch
                  ? context.pop()
                  : context.push(Routes.search, extra: true),
            ),
            centerTitle: true,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(FilterChipsBar.height),
              child: loading ? const LoadingChipsBar() : const FilterChipsBar(),
            ),
          ),
          if (loading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ResultsLoading(fact: _fact),
            )
          else if (error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: ErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(searchResultsProvider),
                ),
              ),
            )
          else ...[
            if (isV2)
              SliverToBoxAdapter(child: ActiveFiltersBar(found: hotels.length)),
            const SliverToBoxAdapter(child: MapBanner()),
            if (hotels.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: isV2 ? const _EmptyStateV2() : const _EmptyState(),
              )
            else
              SliverList.builder(
                itemCount: hotels.length,
                itemBuilder: (context, i) {
                  final hotel = hotels[i];
                  final compared = compare.any((h) => h.id == hotel.id);
                  return HotelResultCard(
                    key: Key('hotel_card_${hotel.id}'),
                    hotel: hotel,
                    city: params.displayCity,
                    nights: params.nights,
                    favorite: favorites.contains(hotel.id),
                    compared: isV2 ? compared : null,
                    compareLocked: compare.length >= compareLimit && !compared,
                    onCompare: () => _toggleCompare(hotel),
                    onTap: () => isV2
                        ? pushOnce(context, Routes.hotelPath(hotel.id))
                        : context.push(Routes.hotelPath(hotel.id)),
                    onFavorite: () =>
                        ref.read(favoritesProvider.notifier).toggle(hotel.id),
                    onPriceInfo: () =>
                        showPriceInfoSheet(context, hotel, params.nights),
                  );
                },
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ],
      ),
    );
  }
}

/// v2: панель внизу выдачи, пока отмечен хотя бы один отель. С одним отелем
/// кнопка неактивна: сравнивать не с чем.
class _CompareBar extends StatelessWidget {
  const _CompareBar({
    required this.count,
    required this.onOpen,
    required this.onClear,
  });

  final int count;
  final VoidCallback onOpen;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('compare_bar'),
      color: AppColors.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count < 2)
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Выберите ещё один отель',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('compare_open'),
                  onPressed: count < 2 ? null : onOpen,
                  child: Text('Сравнить · $count'),
                ),
              ),
              TextButton(
                key: const Key('compare_clear'),
                onPressed: onClear,
                child: const Text('Очистить выбор'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.city,
    required this.dates,
    required this.guests,
    required this.onTap,
  });

  final String city;
  final String dates;
  final int guests;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const secondary = TextStyle(fontSize: 14, color: AppColors.textSecondary);
    return Material(
      key: const Key('results_pill'),
      color: AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                city,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(dates, style: secondary),
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.person_outline,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  Text('$guests', style: secondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// v2: пустая выдача называет причину и сразу предлагает выход: снять условие,
/// которое сужает сильнее всего, сбросить все фильтры или поменять даты.
class _EmptyStateV2 extends ConsumerWidget {
  const _EmptyStateV2();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(filtersProvider);
    final best = bestRelaxation(
      ref.watch(searchResultsProvider).value ?? const [],
      ref.watch(searchProvider),
      filters,
      ref.watch(sortProvider),
    );
    final notifier = ref.read(filtersProvider.notifier);

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Ничего не найдено',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Text(
            key: const Key('empty_hint'),
            filters.isEmpty
                ? 'Попробуйте изменить даты или город'
                : best == null
                ? 'Выбранные условия вместе ничего не дают'
                : 'Условия вместе ничего не дают. Если убрать '
                      '«${best.filter.label}», найдётся '
                      '${formatVariants(best.found)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          if (best != null) ...[
            FilledButton(
              key: const Key('relax_filter'),
              onPressed: () => notifier.apply(best.filter.remove(filters)),
              child: Text('Убрать «${best.filter.label}»'),
            ),
            const SizedBox(height: 8),
          ],
          if (!filters.isEmpty) ...[
            best == null
                ? FilledButton(
                    key: const Key('reset_filters'),
                    onPressed: notifier.reset,
                    child: const Text('Сбросить все фильтры'),
                  )
                : OutlinedButton(
                    key: const Key('reset_filters'),
                    onPressed: notifier.reset,
                    child: const Text('Сбросить все фильтры'),
                  ),
            const SizedBox(height: 4),
          ],
          TextButton(
            key: const Key('change_dates'),
            onPressed: () => context.push(Routes.search, extra: true),
            child: const Text('Изменить даты'),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Ничего не найдено',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          const Text(
            'Попробуйте изменить фильтры',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('reset_filters'),
            onPressed: ref.read(filtersProvider.notifier).reset,
            child: const Text('Сбросить фильтры'),
          ),
        ],
      ),
    );
  }
}
