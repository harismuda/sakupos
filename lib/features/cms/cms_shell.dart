import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/seporsi_logo.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../core/widgets/update_banner.dart';
import '../auth/auth_controller.dart';

class _CmsNavItem {
  const _CmsNavItem({
    required this.route,
    required this.labelBuilder,
    required this.icon,
  });

  final String route;
  final String Function(AppStrings s) labelBuilder;
  final FaIconData icon;
}

final List<_CmsNavItem> _cmsNavItems = [
  _CmsNavItem(
    route: '/cms/menu',
    labelBuilder: (s) => s.cmsMenu,
    icon: FontAwesomeIcons.boxOpen,
  ),
  _CmsNavItem(
    route: '/cms/bundling',
    labelBuilder: (s) => s.cmsBundling,
    icon: FontAwesomeIcons.layerGroup,
  ),
  _CmsNavItem(
    route: '/cms/tables',
    labelBuilder: (s) => s.cmsTables,
    icon: FontAwesomeIcons.chair,
  ),
  _CmsNavItem(
    route: '/cms/discounts',
    labelBuilder: (s) => s.cmsDiscounts,
    icon: FontAwesomeIcons.tag,
  ),
  _CmsNavItem(
    route: '/cms/expenses',
    labelBuilder: (s) => s.cmsExpenses,
    icon: FontAwesomeIcons.receipt,
  ),
  _CmsNavItem(
    route: '/cms/reports',
    labelBuilder: (s) => s.isEn ? 'Financial Reports' : 'Laporan Keuangan',
    icon: FontAwesomeIcons.chartLine,
  ),
  _CmsNavItem(
    route: '/cms/users',
    labelBuilder: (s) => s.cmsUsers,
    icon: FontAwesomeIcons.users,
  ),
  _CmsNavItem(
    route: '/cms/settings',
    labelBuilder: (s) => s.cmsSettings,
    icon: FontAwesomeIcons.gear,
  ),
];

class CmsShell extends ConsumerWidget {
  const CmsShell({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    if (session == null || !session.isAdmin) {
      return Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FaIcon(
                  FontAwesomeIcons.lock,
                  size: 32,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 12),
                Text('Akses Ditolak', style: AppTextStyles.h2),
                const SizedBox(height: 6),
                Text(
                  'Area CMS hanya dapat diakses oleh System Administrator.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 18),
                TouchButton(
                  label: AppStrings.of(context).backToCashier,
                  icon: FontAwesomeIcons.arrowLeft,
                  onPressed: () => context.go('/pos/tables'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isWide = MediaQuery.sizeOf(context).width >= 1024;
    final sidebar = _CmsSidebar(
      currentLocation: currentLocation,
      adminName: session.name,
      closeDrawerOnSelect: !isWide,
    );

    if (isWide) {
      return Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: Row(
            children: [
              SizedBox(width: 236, child: sidebar),
              Container(width: 1, color: AppColors.border),
              Expanded(
                child: Column(
                  children: [
                    const UpdateBanner(),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final s = AppStrings.of(context);
    final activeTitle = _cmsNavItems
        .firstWhere(
          (i) => currentLocation.startsWith(i.route),
          orElse: () => _cmsNavItems.first,
        )
        .labelBuilder(s);

    final isCompactMobile = isCompactMobileContext(context);

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          activeTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.h2.copyWith(
            fontSize: isCompactMobile ? 16 : null,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: isCompactMobile ? 10 : 12),
            child: TouchButton(
              label: s.isEn ? 'Cashier' : 'Kasir',
              icon: FontAwesomeIcons.arrowLeft,
              variant: TouchButtonVariant.outline,
              minHeight: 38,
              padding: EdgeInsets.symmetric(
                horizontal: isCompactMobile ? 10 : 14,
                vertical: 6,
              ),
              onPressed: () => context.go('/pos/tables'),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: AppColors.surface,
        width: isCompactMobile ? 280 : 260,
        child: SafeArea(child: sidebar),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const UpdateBanner(),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _CmsSidebar extends StatelessWidget {
  const _CmsSidebar({
    required this.currentLocation,
    required this.adminName,
    required this.closeDrawerOnSelect,
  });

  final String currentLocation;
  final String adminName;
  final bool closeDrawerOnSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: SeporsiLogo(subtitle: 'CMS Admin', compact: true),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.brandAccentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const FaIcon(
                  FontAwesomeIcons.user,
                  size: 13,
                  color: AppColors.brandAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    adminName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: AppColors.brandPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const StatusPill(label: 'Admin', tone: StatusTone.accent),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView(
              children: [
                for (final item in _cmsNavItems) ...[
                  _SidebarTile(
                    item: item,
                    selected: currentLocation.startsWith(item.route),
                    onTap: () {
                      if (closeDrawerOnSelect) {
                        Navigator.of(context).pop();
                      }
                      context.go(item.route);
                    },
                  ),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
          const Divider(height: 20),
          TouchButton(
            label: AppStrings.of(context).backToCashier,
            icon: FontAwesomeIcons.arrowLeft,
            variant: TouchButtonVariant.outline,
            expanded: true,
            onPressed: () {
              if (closeDrawerOnSelect) {
                Navigator.of(context).pop();
              }
              context.go('/pos/tables');
            },
          ),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _CmsNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: FaIcon(
                  item.icon,
                  size: 14,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.labelBuilder(AppStrings.of(context)),
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontSize: 13.5,
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
