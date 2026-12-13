import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/order_type_toggle.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.categoryLabel,
    required this.price,
    required this.stock,
    required this.orderType,
    required this.inCartQty,
    required this.onTap,
    this.isBundle = false,
    this.savingsAmount = 0,
    this.compact = false,
  });

  final String name;
  final String subtitle;
  final String categoryLabel;
  final int price;
  final int stock;
  final OrderType orderType;
  final int inCartQty;
  final VoidCallback? onTap;
  final bool isBundle;
  final int savingsAmount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = stock <= 0;
    final isLowStock = stock >= 1 && stock <= 3;

    final stockText = isOutOfStock
        ? 'Habis'
        : isLowStock
            ? 'Sisa $stock'
            : 'Stok $stock';
    final stockColor = isOutOfStock
        ? AppColors.danger
        : isLowStock
            ? AppColors.warning
            : AppColors.textMuted;

    final borderColor = inCartQty > 0
        ? AppColors.brandPrimary
        : isBundle
            ? AppColors.brandAccent
            : AppColors.border;

    return Opacity(
      opacity: isOutOfStock ? 0.55 : 1.0,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: isOutOfStock ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.all(compact ? 11 : 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: inCartQty > 0 ? 1.5 : (isBundle ? 1.2 : 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Category / Bundling pill on left, Stock text on right (Penpot 02)
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: isBundle
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandAccentSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Bundling',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.label.copyWith(
                                    color: AppColors.brandAccent,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : Text(
                                categoryLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      stockText,
                      style: AppTextStyles.captionMedium.copyWith(
                        color: stockColor,
                        fontSize: 11.5,
                        fontWeight: (isLowStock || isOutOfStock)
                            ? FontWeight.w600
                            : FontWeight.w500,
                        fontFeatures: AppTextStyles.tabular,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: compact ? 8 : 10),

                // Name + Description
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: compact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h3.copyWith(
                          fontSize: compact ? 13 : 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textMuted,
                            fontSize: compact ? 10.5 : 11.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Bottom row: Price on left + Soft square "+" button on right
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatRupiah(price),
                          maxLines: 1,
                          style: (compact
                                  ? AppTextStyles.priceSmall
                                  : AppTextStyles.priceMedium)
                              .copyWith(
                            fontWeight: FontWeight.w700,
                            color: isOutOfStock
                                ? AppColors.textMuted
                                : orderType == OrderType.online
                                    ? AppColors.online
                                    : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (inCartQty > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandPrimary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$inCartQty×',
                          style: AppTextStyles.label.copyWith(
                            color: Colors.white,
                            fontSize: 10,
                            fontFeatures: AppTextStyles.tabular,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Container(
                      width: compact ? 30 : 32,
                      height: compact ? 30 : 32,
                      decoration: BoxDecoration(
                        color: isOutOfStock
                            ? AppColors.surfaceSubtle
                            : AppColors.brandAccentSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: FaIcon(
                        isOutOfStock
                            ? FontAwesomeIcons.xmark
                            : FontAwesomeIcons.plus,
                        size: 12,
                        color: isOutOfStock
                            ? AppColors.textMuted
                            : AppColors.brandAccent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
