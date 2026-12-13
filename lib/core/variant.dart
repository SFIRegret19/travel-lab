import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Версия приложения. Собирается как отдельный Android-вкус (flavor):
/// v1 — сценарий до улучшений, v2 — с исправленными проблемами ДЗ4.
enum AppVariant {
  v1,
  v2;

  bool get isV2 => this == AppVariant.v2;
}

/// Вкус сборки (`flutter run --flavor v2`); без вкуса (тесты, `flutter test`)
/// это v1. Тесты v2 подменяют провайдер.
final appVariantProvider = Provider<AppVariant>(
  (ref) => appFlavor == 'v2' ? AppVariant.v2 : AppVariant.v1,
);
