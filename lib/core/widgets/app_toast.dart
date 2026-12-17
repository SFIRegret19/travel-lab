import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// v2: короткое уведомление в стиле приложения (тёмная плитка, скругление 14,
/// жёлтое действие) вместо стандартного снекбара Material. Исчезает сам:
/// снекбар с кнопкой по умолчанию висит, пока его не закроют.
void showAppToast(
  BuildContext context,
  String text, {
  Key? key,
  IconData icon = Icons.info_outline_rounded,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        key: key,
        persist: false,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHigh,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: AppColors.accent,
                onPressed: onAction ?? () {},
              ),
      ),
    );
}
