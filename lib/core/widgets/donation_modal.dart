import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/screen_layout.dart';
import 'touch_button.dart';

const String kSaweriaUrl = 'https://saweria.co/harisiskandarmuda20';
const String kSociaBuzzUrl = 'https://sociabuzz.com/harismuda/tribe';

Future<void> _launchDonationUrl(BuildContext context, String url) async {
  final ok = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  );
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Tidak dapat membuka tautan. Pastikan perangkat terhubung internet.',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
  }
}

/// Voluntary developer support dialog shared by POS navbar and CMS Settings.
Future<void> showDonationModal(BuildContext context) async {
  final parentContext = context;
  await showDialog<void>(
    context: parentContext,
    builder: (ctx) {
      final compact = isCompactMobileContext(ctx);
      return Dialog(
        insetPadding: compact
            ? const EdgeInsets.all(12)
            : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.brandAccentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const FaIcon(
                        FontAwesomeIcons.heart,
                        size: 16,
                        color: AppColors.brandAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Dukung Pengembangan', style: AppTextStyles.h2),
                          Text(
                            'Opsional & sukarela - pilih platform favorit Anda',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Kasir inti SakuPOS gratis tanpa batas transaksi & tanpa iklan. Dukungan sukarela Anda membantu pemeliharaan dan pengembangan fitur baru untuk UMKM.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                TouchButton(
                  label: 'Dukung via Saweria',
                  icon: FontAwesomeIcons.heart,
                  variant: TouchButtonVariant.outline,
                  expanded: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _launchDonationUrl(parentContext, kSaweriaUrl);
                  },
                ),
                const SizedBox(height: 10),
                TouchButton(
                  label: 'Dukung via SociaBuzz',
                  icon: FontAwesomeIcons.heart,
                  variant: TouchButtonVariant.outline,
                  expanded: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _launchDonationUrl(parentContext, kSociaBuzzUrl);
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: 'Tutup',
                      variant: TouchButtonVariant.subtle,
                      onPressed: () => Navigator.of(ctx).pop(),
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
}
