import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

enum OrderType {
  dineIn('dine_in', 'Dine In'),
  online('online', 'Online');

  const OrderType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static OrderType fromDb(String value) {
    return value == 'online' ? OrderType.online : OrderType.dineIn;
  }
}

class OrderTypeToggle extends StatelessWidget {
  const OrderTypeToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.expand = false,
  });

  final OrderType value;
  final ValueChanged<OrderType> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final dineInItem = _SegmentItem(
      label: 'Dine In',
      icon: FontAwesomeIcons.store,
      selected: value == OrderType.dineIn,
      activeColor: AppColors.brandPrimary,
      expand: expand,
      onTap: () => onChanged(OrderType.dineIn),
    );
    final onlineItem = _SegmentItem(
      label: 'Online',
      icon: FontAwesomeIcons.bagShopping,
      selected: value == OrderType.online,
      activeColor: AppColors.online,
      expand: expand,
      onTap: () => onChanged(OrderType.online),
    );

    return Container(
      height: expand ? 40 : 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (expand) Expanded(child: dineInItem) else dineInItem,
          const SizedBox(width: 4),
          if (expand) Expanded(child: onlineItem) else onlineItem,
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
    this.expand = false,
  });

  final String label;
  final FaIconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: expand ? 8 : 14,
          vertical: expand ? 5 : 6,
        ),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FaIcon(
              icon,
              size: 13,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.captionMedium.copyWith(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
