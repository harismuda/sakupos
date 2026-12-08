import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/screen_layout.dart';

enum AppToastTone {
  success,
  warning,
  error,
  info,
}

OverlayEntry? _activeToastEntry;

/// Dismisses any currently visible top-right floating toast immediately.
void dismissAppToast() {
  final entry = _activeToastEntry;
  _activeToastEntry = null;
  if (entry != null && entry.mounted) {
    entry.remove();
  }
}

/// Displays a sleek floating notification card in the top-right corner
/// (below the navbar) so it never obscures POS Cash/QRIS buttons, pagination,
/// mobile Sticky Cart Bar, or PIN numpad.
void showAppToast(
  BuildContext context, {
  required String message,
  AppToastTone tone = AppToastTone.success,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  dismissAppToast();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayCtx) => _FloatingToastWidget(
      message: message,
      tone: tone,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
      onDismiss: () {
        if (_activeToastEntry == entry) {
          _activeToastEntry = null;
        }
        if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  _activeToastEntry = entry;
  overlay.insert(entry);
}

class _FloatingToastWidget extends StatefulWidget {
  const _FloatingToastWidget({
    required this.message,
    required this.tone,
    required this.duration,
    required this.onDismiss,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final AppToastTone tone;
  final Duration duration;
  final VoidCallback onDismiss;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<_FloatingToastWidget> createState() => _FloatingToastWidgetState();
}

class _FloatingToastWidgetState extends State<_FloatingToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _autoDismissTimer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      reverseDuration: const Duration(milliseconds: 140),
    );
    _opacity = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));

    _animCtrl.forward();
    _autoDismissTimer = Timer(widget.duration, _close);
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _autoDismissTimer?.cancel();
    if (mounted) {
      await _animCtrl.reverse();
    }
    widget.onDismiss();
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final compact = isCompactMobileWidth(mq.size.width);
    final topOffset = mq.padding.top + (compact ? 64 : 74);

    final (accentColor, softBg, iconData) = switch (widget.tone) {
      AppToastTone.success => (
          AppColors.success,
          AppColors.successSoft,
          FontAwesomeIcons.check,
        ),
      AppToastTone.warning => (
          AppColors.warning,
          AppColors.warningSoft,
          FontAwesomeIcons.triangleExclamation,
        ),
      AppToastTone.error => (
          AppColors.danger,
          AppColors.dangerSoft,
          FontAwesomeIcons.circleExclamation,
        ),
      AppToastTone.info => (
          AppColors.info,
          AppColors.infoSoft,
          FontAwesomeIcons.circleInfo,
        ),
    };

    final card = Material(
      color: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: compact ? double.infinity : 460,
          minWidth: compact ? 0 : 280,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 14,
          vertical: compact ? 10 : 12,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: softBg,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: FaIcon(iconData, size: 13, color: accentColor),
            ),
            const SizedBox(width: 10),
            Flexible(
              fit: compact ? FlexFit.tight : FlexFit.loose,
              child: Text(
                widget.message,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontSize: compact ? 12.5 : 13,
                  color: AppColors.textPrimary,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ),
            if (widget.actionLabel != null && widget.onAction != null) ...[
              const SizedBox(width: 10),
              Material(
                color: accentColor,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () {
                    final action = widget.onAction!;
                    _autoDismissTimer?.cancel();
                    widget.onDismiss();
                    action();
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Text(
                      widget.actionLabel!,
                      style: AppTextStyles.captionMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            InkWell(
              onTap: _close,
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: FaIcon(
                  FontAwesomeIcons.xmark,
                  size: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Positioned(
      top: topOffset,
      right: compact ? 12 : 20,
      left: compact ? 12 : null,
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(
          position: _slide,
          child: card,
        ),
      ),
    );
  }
}
