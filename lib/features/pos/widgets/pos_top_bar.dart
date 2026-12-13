import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/screen_layout.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/donation_modal.dart';
import '../../../core/widgets/seporsi_logo.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/repositories/shift_repository.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';
import 'shift_modals.dart';
import 'today_history_modal.dart';

class PosTopBar extends ConsumerWidget {
  const PosTopBar({super.key, this.isTableList = false});

  final bool isTableList;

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
    final isWide = screenWidth >= 960;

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
            if (!isTableList) ...[
              Tooltip(
                message: 'Kembali ke Daftar Meja',
                child: Material(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: () => context.go('/pos/tables'),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      alignment: Alignment.center,
                      child: const FaIcon(
                        FontAwesomeIcons.chevronLeft,
                        size: 12,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    flex: 2,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 124),
                      child: const SeporsiLogo(compact: true),
                    ),
                  ),
                  if (session != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      flex: 1,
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
            if (activeShift == null) ...[
              TouchButton(
                label: 'Buka Shift',
                variant: TouchButtonVariant.primary,
                minHeight: 38,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onPressed: () => showOpenShiftModal(context),
              ),
              const SizedBox(width: 6),
            ],
            PopupMenuButton<String>(
              key: const Key('mobile_pos_menu_btn'),
              tooltip: 'Menu Kasir',
              onOpened: dismissAppToast,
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
                } else if (value == 'support') {
                  showDonationModal(context);
                } else if (value == 'close_shift' && activeShift != null) {
                  showCloseShiftModal(context, activeShift);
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
                PopupMenuItem<String>(
                  value: 'support',
                  child: Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.heart,
                        size: 14,
                        color: AppColors.brandAccent,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Support',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.brandAccent,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                if (activeShift != null)
                  PopupMenuItem<String>(
                    value: 'close_shift',
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.cashRegister,
                          size: 14,
                          color: AppColors.brandAccent,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Tutup Shift',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.brandAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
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
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 180 : 136),
            child: SeporsiLogo(compact: !isWide),
          ),

          if (!isTableList) ...[
            const SizedBox(width: 14),
            Container(width: 1, height: 24, color: AppColors.border),
            const SizedBox(width: 14),
            Tooltip(
              message: 'Kembali ke Daftar Meja',
              child: Material(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () => context.go('/pos/tables'),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.chevronLeft,
                          size: 11,
                          color: AppColors.textPrimary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          isWide ? 'Daftar Meja' : 'Meja',
                          style: AppTextStyles.captionMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],

          const Spacer(),

          // Light borderless ghost navigation cluster (synced with Penpot)
          _NavbarGhostAction(
            label: 'Riwayat',
            icon: FontAwesomeIcons.receipt,
            onPressed: () => showTodayHistoryModal(context),
          ),

          // FR-POS-01: CMS button ONLY rendered when role == admin
          if (session?.isAdmin == true) ...[
            const SizedBox(width: 4),
            _NavbarGhostAction(
              label: isWide ? 'CMS Admin' : 'CMS',
              icon: FontAwesomeIcons.sliders,
              onPressed: () => context.go('/cms/menu'),
            ),
          ],

          const SizedBox(width: 4),
          _NavbarGhostAction(
            label: isWide ? 'Support' : null,
            icon: FontAwesomeIcons.heart,
            color: AppColors.brandAccent,
            hoverBg: AppColors.brandAccentSoft,
            tooltip: 'Support SakuPOS (Sukarela)',
            onPressed: () => showDonationModal(context),
          ),

          const SizedBox(width: 10),
          Container(width: 1, height: 24, color: AppColors.border),
          const SizedBox(width: 12),

          // Primary operational CTA (Shift status)
          TouchButton(
            label: activeShift == null
                ? (isWide ? 'Buka Shift' : 'Buka')
                : (isWide ? 'Tutup Shift' : 'Shift'),
            icon: activeShift == null
                ? FontAwesomeIcons.cashRegister
                : FontAwesomeIcons.lock,
            variant: activeShift == null
                ? TouchButtonVariant.primary
                : TouchButtonVariant.accent,
            minHeight: 40,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 13 : 10,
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

          if (session != null) ...[
            const SizedBox(width: 10),
            PopupMenuButton<String>(
              key: const Key('pos_user_menu_btn'),
              tooltip: 'Akun & Ganti User',
              onOpened: dismissAppToast,
              offset: const Offset(0, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              onSelected: (value) {
                if (value == 'switch_user') {
                  _handleSwitchUser(context, ref, posState.items.isNotEmpty);
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.name,
                        style: AppTextStyles.bodySemiBold.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      StatusPill(
                        label: session.roleLabel,
                        tone: session.isAdmin
                            ? StatusTone.accent
                            : StatusTone.neutral,
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                if (activeShift != null)
                  PopupMenuItem<String>(
                    value: 'close_shift',
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.cashRegister,
                          size: 14,
                          color: AppColors.brandAccent,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Tutup Shift',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.brandAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                height: 40,
                padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHover,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: session.isAdmin
                            ? AppColors.brandAccentSoft
                            : AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      alignment: Alignment.center,
                      child: FaIcon(
                        FontAwesomeIcons.user,
                        size: 12,
                        color: session.isAdmin
                            ? AppColors.brandAccent
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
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
                              color: AppColors.textPrimary,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            session.isAdmin ? 'Admin' : 'Staff',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10.5,
                              color: session.isAdmin
                                  ? AppColors.brandAccent
                                  : AppColors.textMuted,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const FaIcon(
                      FontAwesomeIcons.chevronDown,
                      size: 10,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavbarGhostAction extends StatelessWidget {
  const _NavbarGhostAction({
    required this.icon,
    required this.onPressed,
    this.label,
    this.color = AppColors.textSecondary,
    this.hoverBg = AppColors.surfaceHover,
    this.tooltip,
  });

  final FaIconData icon;
  final VoidCallback onPressed;
  final String? label;
  final Color color;
  final Color hoverBg;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onPressed,
        hoverColor: hoverBg,
        splashColor: hoverBg,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: label != null ? 10 : 9),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FaIcon(icon, size: 14, color: color),
              if (label != null) ...[
                const SizedBox(width: 7),
                Text(
                  label!,
                  style: AppTextStyles.bodySemiBold.copyWith(
                    color: color == AppColors.textSecondary
                        ? AppColors.textPrimary
                        : color,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return tooltip != null ? Tooltip(message: tooltip!, child: button) : button;
  }
}
