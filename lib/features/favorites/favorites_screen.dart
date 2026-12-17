import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/formatters.dart';
import '../../core/router/push_once.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/photo_placeholder.dart';
import '../../core/widgets/rating_badge.dart';
import '../../data/models/hotel.dart';
import '../compare/compare_state.dart';
import '../results/results_screen.dart';
import 'favorites_state.dart';

/// v2: избранное, разделённое по типам. Отели лежат отдельно от билетов:
/// в клоне есть только отели, «Авиабилеты» и «Ж/д билеты» показывают пустое
/// состояние и обозначают, как избранное расширится на другие сценарии.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hotels = ref.watch(favoritesProvider).values.toList();
    // Тот же выбор «Сравнить», что и на выдаче: можно отметить отели здесь.
    final compare = ref.watch(compareProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        bottomNavigationBar: compare.isEmpty
            ? null
            : CompareBar(
                count: compare.length,
                onOpen: () => context.push(Routes.compare),
                onClear: ref.read(compareProvider.notifier).clear,
              ),
        appBar: AppBar(
          centerTitle: true,
          leading: IconButton(
            key: const Key('favorites_back'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
          title: const Text('Избранное', style: TextStyle(fontSize: 18)),
          bottom: TabBar(
            indicatorColor: AppColors.accent,
            labelColor: AppColors.textPrimary,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [
              Tab(
                key: const Key('fav_tab_hotels'),
                text: hotels.isEmpty ? 'Отели' : 'Отели · ${hotels.length}',
              ),
              const Tab(key: Key('fav_tab_flights'), text: 'Авиабилеты'),
              const Tab(key: Key('fav_tab_trains'), text: 'Ж/д билеты'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _HotelsTab(hotels: hotels),
            const _EmptyTab(
              key: Key('fav_empty_flights'),
              icon: Icons.flight_rounded,
              title: 'Пока ничего нет',
              hint: 'Сохранённые авиабилеты появятся здесь.',
            ),
            const _EmptyTab(
              key: Key('fav_empty_trains'),
              icon: Icons.train_rounded,
              title: 'Пока ничего нет',
              hint: 'Сохранённые билеты на поезд появятся здесь.',
            ),
          ],
        ),
      ),
    );
  }
}

class _HotelsTab extends ConsumerWidget {
  const _HotelsTab({required this.hotels});

  final List<Hotel> hotels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (hotels.isEmpty) {
      return const _EmptyTab(
        key: Key('fav_empty_hotels'),
        icon: Icons.favorite_border_rounded,
        title: 'Пока ничего нет',
        hint: 'Нажмите на сердечко у отеля, и он появится здесь.',
      );
    }
    return ListView.builder(
      key: const Key('fav_hotels_list'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      itemCount: hotels.length,
      itemBuilder: (context, i) {
        final hotel = hotels[i];
        final compared = ref
            .watch(compareProvider)
            .any((h) => h.id == hotel.id);
        return FavoriteCard(
          hotel: hotel,
          onOpen: () => pushOnce(context, Routes.hotelPath(hotel.id)),
          onRemove: () => ref.read(favoritesProvider.notifier).toggle(hotel),
          compared: compared,
          onCompare: () => _toggleCompare(context, ref, hotel),
        );
      },
    );
  }
}

void _toggleCompare(BuildContext context, WidgetRef ref, Hotel hotel) {
  if (ref.read(compareProvider.notifier).toggle(hotel)) return;
  showAppToast(
    context,
    'Можно сравнить не больше трёх отелей',
    key: const Key('compare_limit'),
  );
}

class FavoriteCard extends StatelessWidget {
  const FavoriteCard({
    super.key,
    required this.hotel,
    required this.onOpen,
    required this.onRemove,
    this.compared,
    this.onCompare,
  });

  final Hotel hotel;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  /// v2: отмечен ли отель для сравнения; null скрывает кнопку (v1).
  final bool? compared;
  final VoidCallback? onCompare;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('fav_card_${hotel.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: PhotoPlaceholder(
                  hue: hotel.imageHue,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hotel.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${hotel.type} · ${formatDistance(hotel.distanceKm)}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        RatingBadge(hotel.rating),
                        const SizedBox(width: 8),
                        Text(
                          'от ${formatPrice(hotel.price)} за ночь',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                    if (compared != null) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: Key('fav_compare_${hotel.id}'),
                        onPressed: onCompare,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: compared!
                              ? AppColors.accent
                              : AppColors.textPrimary,
                        ),
                        icon: Icon(
                          compared!
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 20,
                        ),
                        label: const Text('Сравнить'),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: Key('fav_remove_${hotel.id}'),
                tooltip: 'Убрать из избранного',
                onPressed: onRemove,
                icon: const Icon(
                  Icons.favorite_rounded,
                  color: Colors.redAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
  });

  final IconData icon;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
