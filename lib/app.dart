import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_text_styles.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/platform_file.dart';
import 'core/utils/screen_layout.dart';
import 'core/utils/usage_ping.dart';
import 'core/widgets/seporsi_logo.dart';
import 'data/repositories/backup_repository.dart';
import 'data/repositories/onboarding_repository.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/pin_lock_screen.dart';
import 'features/cms/bundling_page.dart';
import 'features/cms/cms_shell.dart';
import 'features/cms/discounts_page.dart';
import 'features/cms/expenses_page.dart';
import 'features/cms/menu_page.dart';
import 'features/cms/reports_page.dart';
import 'features/cms/settings_page.dart';
import 'features/cms/tables_page.dart';
import 'features/cms/users_page.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/pos/pos_screen.dart';
import 'features/pos/table_list_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final _routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AuthState>(authControllerProvider, (_, _) {
    refreshNotifier.refresh();
  });
  ref.listen<AsyncValue<bool>>(needsOnboardingProvider, (_, _) {
    refreshNotifier.refresh();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/lock',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final needsOnboarding =
          ref.read(needsOnboardingProvider).value ?? false;
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (needsOnboarding) {
        return loc == '/onboarding' ? null : '/onboarding';
      }
      if (loc == '/onboarding') {
        return auth.isAuthenticated ? '/pos/tables' : '/lock';
      }

      if (!auth.isAuthenticated) {
        return loc == '/lock' ? null : '/lock';
      }

      if (loc == '/lock' || loc == '/') {
        return '/pos/tables';
      }

      // Role guard: Staff is strictly blocked from all /cms routes
      if (loc.startsWith('/cms') && !(auth.session?.isAdmin ?? false)) {
        return '/pos/tables';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/lock',
        builder: (context, state) => const PinLockScreen(),
      ),
      GoRoute(
        path: '/pos',
        builder: (context, state) => const PosScreen(),
      ),
      GoRoute(
        path: '/pos/tables',
        builder: (context, state) => const TableListScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => CmsShell(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/cms/menu',
            builder: (context, state) => const MenuPage(),
          ),
          GoRoute(
            path: '/cms/bundling',
            builder: (context, state) => const BundlingPage(),
          ),
          GoRoute(
            path: '/cms/tables',
            builder: (context, state) => const TablesPage(),
          ),
          GoRoute(
            path: '/cms/discounts',
            builder: (context, state) => const DiscountsPage(),
          ),
          GoRoute(
            path: '/cms/expenses',
            builder: (context, state) => const ExpensesPage(),
          ),
          GoRoute(
            path: '/cms/reports',
            builder: (context, state) => const ReportsPage(),
          ),
          GoRoute(
            path: '/cms/users',
            builder: (context, state) => const UsersPage(),
          ),
          GoRoute(
            path: '/cms/settings',
            builder: (context, state) => const SettingsPage(),
          ),
        ],
      ),
    ],
  );
});

class SeporsiApp extends ConsumerWidget {
  const SeporsiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(_routerProvider);
    final brandAsync = ref.watch(brandSettingsProvider);
    final displayMode =
        ref.watch(displayModeProvider).value ?? DisplayModeOverride.auto;
    final brand = brandAsync.value ?? const BrandSettings();
    final appTitle = '${brand.storeName} - ${brand.storeTagline}';

    if (brandAsync.hasValue) {
      updateBrowserBranding(
        title: appTitle,
        logoDataUrl: brand.logoPath,
      );
    }

    return MaterialApp.router(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      routerConfig: router,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final size = mq.size;
        final isDesktop = isDesktopPlatformTarget(
          defaultTargetPlatform,
          isWeb: kIsWeb,
        );
        final view = View.maybeOf(context);
        final displayLogicalSize =
            (!kIsWeb && view != null) ? logicalDisplaySizeFromView(view) : null;
        final classificationSize = resolveDeviceClassificationSize(
          viewportSize: size,
          displayLogicalSize: displayLogicalSize,
        );
        final isPhone = resolveIsPhoneMode(
          overrideMode: displayMode,
          isDesktop: isDesktop,
          classificationSize: classificationSize,
        );
        final isPortrait = size.height > size.width;

        final currentTextScale = mq.textScaler.scale(1.0);
        final clampedTextScaler =
            TextScaler.linear(currentTextScale.clamp(0.85, 1.05));

        Widget content;
        if (!isPhone && isPortrait) {
          content = const _LandscapeRequiredGuard();
        } else if (isPhone && !isPortrait) {
          content = const _PortraitRequiredGuard();
        } else if (isPhone && isPortrait) {
          // Phones render natively in portrait without tablet 1180x700 viewport scaling.
          content = _UsagePingGate(
            viewportSize: classificationSize,
            child: MediaQuery(
              data: mq.copyWith(textScaler: clampedTextScaler),
              child: child ?? const SizedBox.shrink(),
            ),
          );
        } else {
          // Adaptive landscape viewport scaling for compact 8"-9" tablets
          // (e.g. Realme Pad Mini: 1340x800px @ 1.5x DPR = 893x533dp, or
          // ~670x352dp at 2.0x DPR with system nav bar) so the full split-view
          // POS & CMS UI never looks zoomed-in while preserving exact aspect ratio.
          const double targetMinWidth = 1180;
          const double targetMinHeight = 700;
          final double widthScale = size.width / targetMinWidth;
          final double heightScale = size.height / targetMinHeight;
          final double scale = (widthScale < heightScale ? widthScale : heightScale)
              .clamp(0.50, 1.0);

          if (scale >= 0.999) {
            content = _UsagePingGate(
              viewportSize: classificationSize,
              child: MediaQuery(
                data: mq.copyWith(textScaler: clampedTextScaler),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          } else {
            final logicalSize = Size(size.width / scale, size.height / scale);
            EdgeInsets scaleInsets(EdgeInsets e) => EdgeInsets.fromLTRB(
                  e.left / scale,
                  e.top / scale,
                  e.right / scale,
                  e.bottom / scale,
                );

            content = _UsagePingGate(
              viewportSize: classificationSize,
              child: FittedBox(
                fit: BoxFit.fill,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: logicalSize.width,
                  height: logicalSize.height,
                  child: MediaQuery(
                    data: mq.copyWith(
                      size: logicalSize,
                      padding: scaleInsets(mq.padding),
                      viewPadding: scaleInsets(mq.viewPadding),
                      viewInsets: scaleInsets(mq.viewInsets),
                      textScaler: clampedTextScaler,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          }
        }

        return _OrientationSyncGate(
          preferPortrait: isPhone,
          child: content,
        );
      },
    );
  }
}

class _UsagePingGate extends ConsumerStatefulWidget {
  const _UsagePingGate({
    required this.viewportSize,
    required this.child,
  });

  final Size viewportSize;
  final Widget child;

  @override
  ConsumerState<_UsagePingGate> createState() => _UsagePingGateState();
}

class _UsagePingGateState extends ConsumerState<_UsagePingGate> {
  bool _triggered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _triggered) return;
      _triggered = true;
      final backupRepo = ref.read(backupRepositoryProvider);
      sendDailyUsagePingIfNeeded(
        backupRepo: backupRepo,
        viewportSize: widget.viewportSize,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _OrientationSyncGate extends StatefulWidget {
  const _OrientationSyncGate({
    required this.preferPortrait,
    required this.child,
  });

  final bool preferPortrait;
  final Widget child;

  @override
  State<_OrientationSyncGate> createState() => _OrientationSyncGateState();
}

class _OrientationSyncGateState extends State<_OrientationSyncGate> {
  bool? _lastAppliedPortrait;

  void _syncIfNeeded() {
    if (kIsWeb || isDesktopPlatformTarget(defaultTargetPlatform, isWeb: false)) {
      return;
    }
    if (_lastAppliedPortrait == widget.preferPortrait) return;
    _lastAppliedPortrait = widget.preferPortrait;
    SystemChrome.setPreferredOrientations(
      widget.preferPortrait
          ? const [
              DeviceOrientation.portraitUp,
              DeviceOrientation.portraitDown,
            ]
          : const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ],
    );
  }

  @override
  void initState() {
    super.initState();
    _syncIfNeeded();
  }

  @override
  void didUpdateWidget(covariant _OrientationSyncGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIfNeeded();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PortraitRequiredGuard extends ConsumerWidget {
  const _PortraitRequiredGuard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = ref.watch(brandSettingsProvider).value ?? const BrandSettings();
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SeporsiLogo(large: true),
                  const SizedBox(height: 16),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.screen_rotation_rounded,
                      size: 26,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Putar HP ke Mode Portrait',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Untuk layar HP, gunakan ${brand.storeName} dalam posisi tegak (portrait).',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () {
                      ref
                          .read(backupRepositoryProvider)
                          .saveDisplayMode(DisplayModeOverride.tablet);
                    },
                    child: const Text('Ini Tablet? Gunakan Mode Tablet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LandscapeRequiredGuard extends ConsumerWidget {
  const _LandscapeRequiredGuard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = ref.watch(brandSettingsProvider).value ?? const BrandSettings();
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SeporsiLogo(large: true),
                  const SizedBox(height: 20),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.screen_rotation_rounded,
                      size: 28,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Putar Perangkat ke Mode Landscape',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aplikasi ${brand.storeName} hanya dapat digunakan dalam orientasi mendatar (landscape).',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () {
                      ref
                          .read(backupRepositoryProvider)
                          .saveDisplayMode(DisplayModeOverride.phone);
                    },
                    child: const Text('Ini HP? Gunakan Mode HP'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
