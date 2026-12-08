import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/screen_layout.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/order_type_toggle.dart';
import '../../../core/widgets/seporsi_logo.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/repositories/shift_repository.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';
import 'shift_modals.dart';
import 'today_history_modal.dart';

class PosTopBar extends ConsumerWidget {
  const PosTopBar({super.key});

  Future<void> _handleSwitchUser(
    BuildContext context,
    WidgetRef ref,
    bool cartNotEmpty,
  ) async {
    if (cartNotEmpty) {
      final confirm = await showConfirmDialog(
        context,
        title: 'Ganti User / Kunci Kasir?',
        message:
            'Keranjang saat ini masih berisi item yang belum dibayar. Yakin ingin mengunci kasir dan mengosongkan keranjang?',
        confirmLabel: 'Ya, Kunci Kasir',
        destructive: true,
      );
      if (!confirm) return;
      ref.read(posControllerProvider.notifier).clearCart();
    }
    ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    final posState = ref.watch(posControllerProvider);
    final activeShift = ref.watch(activeShiftProvider).value;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactMobile = isCompactMobileWidth(screenWidth);
    final isWide = screenWidth >= 1024;
    final isExtraWide = screenWidth >= 1240;

    if (isCompactMobile) {
      return Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            bottom: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 128),
                    child: const SeporsiLogo(compact: true),
                  ),
                  if (session != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.captionMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            activeShift != null
                                ? 'Shift #${activeShift.id}'
                                : 'Shift tutup',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10,
                              color: activeShift != null
                                  ? AppColors.success
                                  : AppColors.warning,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            TouchButton(
              label: activeShift == null ? 'Buka Shift' : 'Tutup Shift',
              variant: activeShift == null
                  ? TouchButtonVariant.accent
                  : TouchButtonVariant.success,
              minHeight: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              onPressed: () {
                if (activeShift == null) {
                  showOpenShiftModal(context);
                } else {
                  showCloseShiftModal(context, activeShift);
                }
              },
            ),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              key: const Key('mobile_pos_menu_btn'),
              tooltip: 'Menu Kasir',
              offset: const Offset(0, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              onSelected: (value) {
                if (value == 'history') {
                  showTodayHistoryModal(context);
                } else if (value == 'cms') {
                  context.go('/cms/menu');
                } else if (value == 'switch_user') {
                  _handleSwitchUser(context, ref, posState.items.isNotEmpty);
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem<String>(
                  value: 'history',
                  child: Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.receipt,
                        size: 14,
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 10),
                      Text('Riwayat Hari Ini', style: AppTextStyles.bodyMedium),
                    ],
                  ),
                ),
                if (session?.isAdmin == true)
                  PopupMenuItem<String>(
                    value: 'cms',
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.sliders,
                          size: 14,
                          color: AppColors.brandPrimary,
                        ),
                        const SizedBox(width: 10),
                        Text('CMS Admin', style: AppTextStyles.bodyMedium),
                      ],
                    ),
                  ),
                const PopupMenuDivider(),
                PopupMenuItem<String>(
                  value: 'switch_user',
                  child: Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.lock,
                        size: 14,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Ganti User',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.border),
                ),
                alignment: Alignment.center,
                child: const FaIcon(
                  FontAwesomeIcons.bars,
                  size: 15,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 14 : 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 170 : 130),
            child: SeporsiLogo(compact: !isWide),
          ),
          if (isWide) ...[
            const SizedBox(width: 12),
            Container(width: 1, height: 28, color: AppColors.border),
            const SizedBox(width: 12),
          ] else
            const SizedBox(width: 8),

          Expanded(
            child: session == null
                ? const SizedBox.shrink()
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isExtraWide) ...[
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: session.isAdmin
                                ? AppColors.brandAccentSoft
                                : AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: FaIcon(
                            FontAwesomeIcons.user,
                            size: 13,
                            color: session.isAdmin
                                ? AppColors.brandAccent
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySemiBold.copyWith(
                                fontSize: 13,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            StatusPill(
                              label: isWide
                                  ? session.roleLabel
                                  : (session.isAdmin ? 'Admin' : 'Staff'),
                              tone: session.isAdmin
                                  ? StatusTone.accent
                                  : StatusTone.neutral,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),

          const SizedBox(width: 8),

          OrderTypeToggle(
            value: posState.orderType,
            onChanged: (type) {
              ref.read(posControllerProvider.notifier).setOrderType(type);
            },
          ),

          SizedBox(width: isWide ? 8 : 6),
          TouchButton(
            label: activeShift == null
                ? (isWide ? 'Buka Shift' : 'Buka')
                : (isWide ? 'Tutup Shift' : 'Shift'),
            icon: activeShift == null
                ? FontAwesomeIcons.cashRegister
                : FontAwesomeIcons.lock,
            variant: activeShift == null
                ? TouchButtonVariant.accent
                : TouchButtonVariant.success,
            minHeight: 42,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 11 : 8,
              vertical: 8,
            ),
            onPressed: () {
              if (activeShift == null) {
                showOpenShiftModal(context);
              } else {
                showCloseShiftModal(context, activeShift);
              }
            },
          ),

          SizedBox(width: isWide ? 8 : 6),
          TouchButton(
            label: 'Riwayat',
            icon: FontAwesomeIcons.receipt,
            variant: TouchButtonVariant.outline,
            minHeight: 42,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 11 : 8,
              vertical: 8,
            ),
            onPressed: () => showTodayHistoryModal(context),
          ),

          // FR-POS-01: CMS button ONLY rendered when role == admin
          if (session?.isAdmin == true) ...[
            SizedBox(width: isWide ? 8 : 6),
            TouchButton(
              label: isWide ? 'CMS Admin' : 'CMS',
              icon: FontAwesomeIcons.sliders,
              variant: TouchButtonVariant.outline,
              minHeight: 42,
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 11 : 9,
                vertical: 8,
              ),
              onPressed: () => context.go('/cms/menu'),
            ),
          ],

          SizedBox(width: isWide ? 8 : 6),
          TouchButton(
            label: isExtraWide ? 'Ganti User' : 'Kunci',
            icon: FontAwesomeIcons.lock,
            variant: TouchButtonVariant.subtle,
            minHeight: 42,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 11 : 9,
              vertical: 8,
            ),
            onPressed: () =>
                _handleSwitchUser(context, ref, posState.items.isNotEmpty),
          ),
        ],
      ),
    );
  }
}
