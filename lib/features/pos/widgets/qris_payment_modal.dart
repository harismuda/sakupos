import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/platform_file.dart';
import '../../../core/utils/screen_layout.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/db/app_database.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/pos_repository.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';

/// FR-PAY-02: Static offline QRIS payment modal with merchant QR image from local storage.
class QrisPaymentModal extends ConsumerStatefulWidget {
  const QrisPaymentModal({
    super.key,
    required this.totalAmount,
  });

  final int totalAmount;

  @override
  ConsumerState<QrisPaymentModal> createState() => _QrisPaymentModalState();
}

class _QrisPaymentModalState extends ConsumerState<QrisPaymentModal> {
  String _invoicePreview = '...';
  String _storeName = 'SakuPOS';
  String _qrisNmid = '';
  String _qrisPath = '';
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    final posRepo = ref.read(posRepositoryProvider);
    final backupRepo = ref.read(backupRepositoryProvider);
    final invoice = await posRepo.previewNextInvoiceNo();
    final store =
        await backupRepo.getSetting('store_name', fallback: 'SakuPOS');
    final nmid = await backupRepo.getSetting('qris_nmid');
    final qrPath = await backupRepo.getSetting('qris_image_path');

    if (!mounted) return;
    setState(() {
      _invoicePreview = invoice;
      _storeName = store.isEmpty ? 'SakuPOS' : store;
      _qrisNmid = nmid;
      _qrisPath = qrPath;
    });
  }

  Future<void> _confirmReceived() async {
    if (_submitting) return;
    final session = ref.read(authControllerProvider).session;
    if (session == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final tx = await ref
          .read(posControllerProvider.notifier)
          .completeCheckout(
            session: session,
            paymentMethod: 'qris',
            cashReceived: widget.totalAmount,
          );
      if (mounted) {
        Navigator.of(context).pop<Transaction>(tx);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasCustomQr = hasValidQrisImage(_qrisPath);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = isCompactMobileWidth(screenWidth);
    final qrBoxSize = isCompact
        ? math.min(200.0, math.max(150.0, screenWidth - 110))
        : (hasCustomQr ? 220.0 : 200.0);

    return Dialog(
      insetPadding: isCompact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isCompact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.infoSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.qrcode,
                      size: 16,
                      color: AppColors.info,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppStrings.of(context).qrisPaymentTitle,
                            style: AppTextStyles.h2),
                        Text(
                          'Nota: $_invoicePreview',
                          style: AppTextStyles.numericCaption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Total Banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.infoSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.info.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Total Tagihan',
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.info,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(widget.totalAmount),
                      style: AppTextStyles.display.copyWith(
                        color: AppColors.brandPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // QR Image Frame
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHover,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Text(
                      _storeName,
                      style: AppTextStyles.h3,
                    ),
                    if (_qrisNmid.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'NMID: $_qrisNmid',
                        style: AppTextStyles.numericCaption,
                      ),
                    ],
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: buildQrisImageWidget(
                        _qrisPath,
                        width: qrBoxSize,
                        height: qrBoxSize,
                      ),
                    ),
                    if (!hasCustomQr) ...[
                      const SizedBox(height: 10),
                      const StatusPill(
                        label: 'QRIS belum diunggah',
                        tone: StatusTone.warning,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Admin dapat mengunggah gambar QRIS toko melalui CMS → User & Pengaturan.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption,
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      Text(
                        'Tunjukkan kode QR ke pelanggan lalu pastikan dana masuk sebelum konfirmasi.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ],
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: AppStrings.of(context).cancel,
                      variant: TouchButtonVariant.outline,
                      expanded: true,
                      onPressed:
                          _submitting ? null : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TouchButton(
                      label: AppStrings.of(context).isEn
                          ? 'Payment Received'
                          : 'Pembayaran Diterima',
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.info,
                      expanded: true,
                      loading: _submitting,
                      onPressed: _confirmReceived,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
