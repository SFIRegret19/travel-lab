import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/formatters.dart';
import '../../core/router/push_once.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_placeholder.dart';
import 'favorites_screen.dart';
import 'favorites_state.dart';

/// v1, как в оригинале: «Мои места» с двумя строками, «Создать список» и
/// «Сравнить». Это просто папка с отелями, таблицы сравнения у неё нет.
class MyPlacesScreen extends ConsumerWidget {
  const MyPlacesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(favoritesProvider).values.toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('places_back'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Text(
            'Мои места',
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 32),
          const _PlacesRow(
            key: Key('places_create'),
            title: 'Создать список',
            subtitle: 'Жильё и места',
            cover: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.all(Radius.circular(26)),
              ),
              child: Icon(Icons.add_rounded, size: 36),
            ),
          ),
          const SizedBox(height: 20),
          _PlacesRow(
            key: const Key('places_compare'),
            title: 'Сравнить',
            subtitle: saved.isEmpty
                ? 'Пока ничего нет'
                : formatLodgingCount(saved.length),
            cover: PhotoPlaceholder(
              hue: saved.isEmpty ? 30 : saved.first.imageHue,
              borderRadius: BorderRadius.circular(26),
            ),
            trailing: const Icon(Icons.more_horiz_rounded),
            onTap: () => pushOnce(context, Routes.compareList),
          ),
        ],
      ),
    );
  }
}

class _PlacesRow extends StatelessWidget {
  const _PlacesRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.cover,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget cover;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(26),
      child: Row(
        children: [
          SizedBox(width: 98, height: 98, child: cover),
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
          ?trailing,
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// v1: экран «Сравнить», как в оригинале: сохранённые отели списком карточек.
/// Таблицы сравнения по параметрам здесь нет, это и есть проблема 1.
class CompareListScreen extends ConsumerWidget {
  const CompareListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(favoritesProvider).values.toList();

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: const Icon(Icons.search_rounded),
        title: const Text('Сравнить', style: TextStyle(fontSize: 18)),
        actions: [
          const Icon(Icons.share_outlined),
          IconButton(
            key: const Key('compare_close'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.pop(),
          ),
        ],
      ),
      body: saved.isEmpty
          ? const Center(
              key: Key('compare_empty'),
              child: Text(
                'Пока ничего нет',
                style: TextStyle(fontSize: 18, color: AppColors.textSecondary),
              ),
            )
          : ListView.builder(
              key: const Key('compare_list'),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: saved.length,
              itemBuilder: (context, i) {
                final hotel = saved[i];
                return FavoriteCard(
                  hotel: hotel,
                  onOpen: () => pushOnce(context, Routes.hotelPath(hotel.id)),
                  onRemove: () =>
                      ref.read(favoritesProvider.notifier).toggle(hotel),
                );
              },
            ),
    );
  }
}
