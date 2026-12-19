import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/screen_layout.dart';
import 'touch_button.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) async {
  final s = AppStrings.of(context);
  final effectiveConfirm =
      confirmLabel ?? (s.isEn ? 'Yes, Continue' : 'Ya, Lanjutkan');
  final effectiveCancel = cancelLabel ?? s.cancel;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isCompact = isCompactMobileContext(ctx);
      return Dialog(
        insetPadding: isCompact
            ? const EdgeInsets.all(12)
            : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.h2),
                const SizedBox(height: 10),
                Text(
                  message,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                if (isCompact)
                  Row(
                    children: [
                      Expanded(
                        child: TouchButton(
                          label: effectiveCancel,
                          variant: TouchButtonVariant.outline,
                          expanded: true,
                          onPressed: () => Navigator.of(ctx).pop(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TouchButton(
                          label: effectiveConfirm,
                          variant: destructive
                              ? TouchButtonVariant.danger
                              : TouchButtonVariant.primary,
                          expanded: true,
                          onPressed: () => Navigator.of(ctx).pop(true),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TouchButton(
                        label: effectiveCancel,
                        variant: TouchButtonVariant.outline,
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                      const SizedBox(width: 10),
                      TouchButton(
                        label: effectiveConfirm,
                        variant: destructive
                            ? TouchButtonVariant.danger
                            : TouchButtonVariant.primary,
                        onPressed: () => Navigator.of(ctx).pop(true),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}
