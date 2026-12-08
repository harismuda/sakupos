import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/pin_hasher.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/seporsi_logo.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/repositories/onboarding_repository.dart';
import '../auth/auth_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _storeNameCtrl = TextEditingController(text: '');
  final _taglineCtrl = TextEditingController(text: '');
  final _adminNameCtrl = TextEditingController(text: 'Admin');
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();

  int _step = 0; // 0: Usaha, 1: PIN Admin, 2: Katalog Awal
  bool _loadSampleData = true;
  bool _obscurePin = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _taglineCtrl.dispose();
    _adminNameCtrl.dispose();
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  void _nextStep() {
    setState(() => _error = null);

    if (_step == 0) {
      if (_storeNameCtrl.text.trim().isEmpty) {
        setState(() => _error = 'Masukkan nama usaha atau kedai Anda dulu.');
        return;
      }
      setState(() => _step = 1);
      return;
    }

    if (_step == 1) {
      final pin = _pinCtrl.text.trim();
      final confirm = _confirmPinCtrl.text.trim();
      if (!PinHasher.isValidPinFormat(pin)) {
        setState(() => _error = 'PIN Admin wajib tepat 6 digit angka.');
        return;
      }
      if (pin != confirm) {
        setState(() => _error = 'Konfirmasi PIN belum sama. Periksa kembali.');
        return;
      }
      setState(() => _step = 2);
      return;
    }
  }

  void _prevStep() {
    if (_step == 0 || _submitting) return;
    setState(() {
      _error = null;
      _step--;
    });
  }

  Future<void> _finish() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final session = await ref
          .read(onboardingRepositoryProvider)
          .completeOnboarding(
            storeName: _storeNameCtrl.text.trim(),
            storeTagline: _taglineCtrl.text.trim(),
            adminName: _adminNameCtrl.text.trim(),
            adminPin: _pinCtrl.text.trim(),
            loadSampleData: _loadSampleData,
          );
      if (!mounted) return;
      ref.read(authControllerProvider.notifier).authenticateSession(session);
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
    final compact = isCompactMobileContext(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 24,
                vertical: compact ? 16 : 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Container(
                  padding: EdgeInsets.all(compact ? 18 : 28),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: SeporsiLogo(
                          compact: compact,
                          subtitle: 'Setup Cepat 30 Detik',
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Stepper indicator
                      _StepIndicator(currentStep: _step),
                      const SizedBox(height: 20),

                      if (_step == 0) _buildStoreStep(),
                      if (_step == 1) _buildPinStep(),
                      if (_step == 2) _buildCatalogStep(),

                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.dangerSoft,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            children: [
                              const FaIcon(
                                FontAwesomeIcons.circleExclamation,
                                size: 14,
                                color: AppColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: AppTextStyles.captionMedium.copyWith(
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 22),

                      Row(
                        children: [
                          if (_step > 0) ...[
                            Expanded(
                              child: TouchButton(
                                label: 'Kembali',
                                variant: TouchButtonVariant.outline,
                                expanded: true,
                                onPressed: _submitting ? null : _prevStep,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            flex: 2,
                            child: TouchButton(
                              key: Key(
                                _step < 2
                                    ? 'onboarding_next_btn'
                                    : 'onboarding_finish_btn',
                              ),
                              label: _step < 2
                                  ? 'Lanjut'
                                  : 'Mulai Pakai SakuPOS',
                              icon: _step < 2
                                  ? FontAwesomeIcons.arrowRight
                                  : FontAwesomeIcons.check,
                              variant: TouchButtonVariant.accent,
                              expanded: true,
                              loading: _submitting,
                              onPressed: _step < 2 ? _nextStep : _finish,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStoreStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Kenalkan Usaha Anda', style: AppTextStyles.h2),
        const SizedBox(height: 4),
        Text(
          'Nama usaha akan tampil di header kasir & struk belanja. Logo bisa diunggah nanti di Pengaturan.',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 16),
        Text('Nama Usaha / Toko *', style: AppTextStyles.captionMedium),
        const SizedBox(height: 6),
        TextField(
          key: const Key('onboarding_store_name_field'),
          controller: _storeNameCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: const InputDecoration(
            hintText: 'Contoh: Kedai Kopi Nusantara',
          ),
        ),
        const SizedBox(height: 12),
        Text('Tagline / Jenis Usaha (Opsional)', style: AppTextStyles.captionMedium),
        const SizedBox(height: 6),
        TextField(
          key: const Key('onboarding_tagline_field'),
          controller: _taglineCtrl,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => _nextStep(),
          decoration: const InputDecoration(
            hintText: 'Contoh: Coffee & Bakery',
          ),
        ),
      ],
    );
  }

  Widget _buildPinStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Buat PIN Admin 6 Digit', style: AppTextStyles.h2),
        const SizedBox(height: 4),
        Text(
          'PIN ini digunakan untuk membuka kasir dan mengakses menu CMS Admin. Simpan baik-baik ya.',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 14),
        Text('Nama Pemilik / Admin', style: AppTextStyles.captionMedium),
        const SizedBox(height: 6),
        TextField(
          key: const Key('onboarding_admin_name_field'),
          controller: _adminNameCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(hintText: 'Admin'),
        ),
        const SizedBox(height: 12),
        Text('PIN Admin (6 Digit Angka) *', style: AppTextStyles.captionMedium),
        const SizedBox(height: 6),
        TextField(
          key: const Key('onboarding_pin_field'),
          controller: _pinCtrl,
          obscureText: _obscurePin,
          maxLength: 6,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.next,
          style: AppTextStyles.numericBody.copyWith(letterSpacing: 4),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(
            hintText: '••••••',
            counterText: '',
            suffixIcon: IconButton(
              tooltip: _obscurePin ? 'Tampilkan PIN' : 'Sembunyikan PIN',
              icon: FaIcon(
                _obscurePin ? FontAwesomeIcons.eye : FontAwesomeIcons.eyeSlash,
                size: 14,
                color: AppColors.textMuted,
              ),
              onPressed: () => setState(() => _obscurePin = !_obscurePin),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Ulangi PIN Admin *', style: AppTextStyles.captionMedium),
        const SizedBox(height: 6),
        TextField(
          key: const Key('onboarding_confirm_pin_field'),
          controller: _confirmPinCtrl,
          obscureText: _obscurePin,
          maxLength: 6,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: AppTextStyles.numericBody.copyWith(letterSpacing: 4),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _nextStep(),
          decoration: const InputDecoration(
            hintText: '••••••',
            counterText: '',
          ),
        ),
      ],
    );
  }

  Widget _buildCatalogStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pilih Katalog Awal', style: AppTextStyles.h2),
        const SizedBox(height: 4),
        Text(
          'Ingin langsung coba alur transaksi dengan menu contoh, atau mulai dari katalog kosong?',
          style: AppTextStyles.caption,
        ),
        const SizedBox(height: 14),
        _CatalogChoiceCard(
          key: const Key('onboarding_choice_sample'),
          selected: _loadSampleData,
          icon: FontAwesomeIcons.mugHot,
          title: 'Muat Data Contoh UMKM',
          badge: 'Disarankan',
          subtitle:
              '6 menu kopi & snack, 1 paket bundling, dan 1 diskon promo. Bisa dihapus dalam 1 klik kapan saja.',
          onTap: () => setState(() => _loadSampleData = true),
        ),
        const SizedBox(height: 10),
        _CatalogChoiceCard(
          key: const Key('onboarding_choice_empty'),
          selected: !_loadSampleData,
          icon: FontAwesomeIcons.layerGroup,
          title: 'Mulai dengan Katalog Kosong',
          subtitle:
              'Langsung siap untuk menambahkan kategori dan daftar menu asli usaha Anda di CMS.',
          onTap: () => setState(() => _loadSampleData = false),
        ),
      ],
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    const labels = ['Usaha', 'PIN Admin', 'Katalog'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= currentStep
                        ? AppColors.brandAccent
                        : AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${i + 1}. ${labels[i]}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: i == currentStep
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: i <= currentStep
                        ? AppColors.brandPrimary
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (i < labels.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _CatalogChoiceCard extends StatelessWidget {
  const _CatalogChoiceCard({
    super.key,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final bool selected;
  final FaIconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandAccentSoft : AppColors.surfaceHover,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.brandAccent : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selected ? AppColors.brandAccent : AppColors.surface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: selected ? AppColors.brandAccent : AppColors.border,
                  ),
                ),
                alignment: Alignment.center,
                child: FaIcon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, style: AppTextStyles.bodySemiBold),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandAccent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badge!,
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: AppTextStyles.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
