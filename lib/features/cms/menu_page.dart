import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/screen_layout.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/onboarding_repository.dart';

final _allCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchCategories();
});

final _allProductsProvider = StreamProvider<List<ProductWithCategory>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchProducts();
});

class MenuPage extends ConsumerStatefulWidget {
  const MenuPage({super.key});

  @override
  ConsumerState<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends ConsumerState<MenuPage> {
  int? _selectedCategoryId;
  String _search = '';

  void _showSnack(String message, {bool isError = false}) {
    showAppToast(
      context,
      message: message,
      tone: isError ? AppToastTone.error : AppToastTone.success,
    );
  }

  Future<void> _openProductDrawer(
    List<Category> categories, {
    Product? existing,
  }) async {
    if (categories.isEmpty) {
      _showSnack('Buat minimal satu kategori terlebih dahulu.', isError: true);
      return;
    }
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Form Menu',
      barrierColor: Colors.black45,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, _, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.surface,
            child: SizedBox(
              width: MediaQuery.sizeOf(ctx).width < 520
                  ? MediaQuery.sizeOf(ctx).width
                  : 460,
              height: double.infinity,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: _ProductFormDrawer(
                  categories: categories,
                  existing: existing,
                  onSaved: (msg) => _showSnack(msg),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openCategoryManager() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _CategoryManagerDialog(),
    );
  }

  Future<void> _confirmClearSampleData() async {
    final isEn = AppStrings.of(context).isEn;
    final ok = await showConfirmDialog(
      context,
      title: isEn ? 'Clear All Sample Data?' : 'Hapus Semua Data Contoh?',
      message: isEn
          ? 'Onboarding sample menu, categories, bundles, and discounts will be removed. Items you added yourself stay safe.'
          : 'Menu, kategori, bundling, dan diskon contoh bawaan onboarding akan dihapus. Menu asli yang Anda tambahkan sendiri tetap aman.',
      confirmLabel: isEn ? 'Yes, Clear Sample Data' : 'Ya, Hapus Data Contoh',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(onboardingRepositoryProvider).clearSampleData();
    if (mounted) {
      _showSnack(
        isEn
            ? 'Sample data cleared. Ready for your real menu!'
            : 'Data contoh berhasil dihapus. Katalog siap diisi menu asli!',
      );
    }
  }

  Future<void> _deleteProduct(Product product) async {
    final isEn = AppStrings.of(context).isEn;
    final ok = await showConfirmDialog(
      context,
      title: isEn
          ? 'Delete Menu "${product.name}"?'
          : 'Hapus Menu "${product.name}"?',
      message: isEn
          ? 'This menu will be permanently deleted from the catalog. Past transaction history remains safe.'
          : 'Menu akan dihapus permanen dari katalog. Riwayat transaksi lama tetap tersimpan aman.',
      confirmLabel: isEn ? 'Yes, Delete Menu' : 'Ya, Hapus Menu',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteProduct(product.id);
      if (mounted) {
        _showSnack('Menu "${product.name}" berhasil dihapus.');
      }
    } catch (e) {
      if (mounted) {
        _showSnack(e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(_allCategoriesProvider).value ?? const [];
    final products = ref.watch(_allProductsProvider).value ?? const [];
    final sampleDataLoaded = ref.watch(sampleDataLoadedProvider).value ?? false;

    final q = _search.trim().toLowerCase();
    final filtered = products.where((p) {
      if (_selectedCategoryId != null &&
          p.product.categoryId != _selectedCategoryId) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.product.name.toLowerCase().contains(q) ||
          p.product.description.toLowerCase().contains(q) ||
          p.categoryName.toLowerCase().contains(q);
    }).toList();

    final isCompact = isCompactMobileContext(context);

    return Padding(
      padding: EdgeInsets.all(isCompact ? 14 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppStrings.of(context).cmsMenu, style: AppTextStyles.h1),
                  Text(
                    AppStrings.of(context).isEn
                        ? 'Manage products, daily stock, and Dual Pricing (Dine In & Online)'
                        : 'Kelola produk, stok harian, dan tarif Dual Pricing (Dine In & Online)',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TouchButton(
                    label: AppStrings.of(context).isEn
                        ? 'Manage Categories'
                        : 'Kelola Kategori',
                    icon: FontAwesomeIcons.sliders,
                    variant: TouchButtonVariant.outline,
                    minHeight: isCompact ? 40 : 44,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 12 : 16,
                      vertical: 8,
                    ),
                    onPressed: _openCategoryManager,
                  ),
                  TouchButton(
                    label: AppStrings.of(context).isEn
                        ? 'Add Menu'
                        : 'Tambah Menu',
                    icon: FontAwesomeIcons.plus,
                    variant: TouchButtonVariant.accent,
                    minHeight: isCompact ? 40 : 44,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 12 : 16,
                      vertical: 8,
                    ),
                    onPressed: () => _openProductDrawer(categories),
                  ),
                ],
              ),
            ],
          ),
          if (sampleDataLoaded) ...[
            const SizedBox(height: 12),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 12 : 16,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.infoSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.3),
                ),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.mugHot,
                        size: 14,
                        color: AppColors.info,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          AppStrings.of(context).isEn
                              ? 'Sample UMKM data is active. Remove anytime when ready to use your real menu.'
                              : 'Data contoh UMKM sedang aktif. Hapus kapan saja saat siap pakai menu asli.',
                          style: AppTextStyles.captionMedium.copyWith(
                            color: AppColors.info,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TouchButton(
                    key: const Key('clear_sample_data_btn'),
                    label: AppStrings.of(context).isEn
                        ? 'Clear Sample Data'
                        : 'Hapus Data Contoh',
                    icon: FontAwesomeIcons.trash,
                    variant: TouchButtonVariant.outline,
                    minHeight: 36,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    onPressed: _confirmClearSampleData,
                  ),
                ],
              ),
            ),
          ],

          SizedBox(height: isCompact ? 12 : 18),

          // Filter bar
          if (isCompact) ...[
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: AppStrings.of(context).isEn
                    ? 'Search menu name...'
                    : 'Cari nama menu...',
                fillColor: AppColors.surface,
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 12, right: 8),
                  child: FaIcon(
                    FontAwesomeIcons.magnifyingGlass,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _FilterChipButton(
                    label: '${AppStrings.of(context).allShort} (${products.length})',
                    selected: _selectedCategoryId == null,
                    onTap: () => setState(() => _selectedCategoryId = null),
                  ),
                  for (final c in categories) ...[
                    const SizedBox(width: 8),
                    _FilterChipButton(
                      label: c.isActive ? c.name : '${c.name} (Nonaktif)',
                      selected: _selectedCategoryId == c.id,
                      onTap: () => setState(() => _selectedCategoryId = c.id),
                    ),
                  ],
                ],
              ),
            ),
          ] else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: InputDecoration(
                      hintText: AppStrings.of(context).isEn
                          ? 'Search menu name...'
                          : 'Cari nama menu...',
                      fillColor: AppColors.surface,
                      prefixIcon: const Padding(
                        padding: EdgeInsets.only(left: 12, right: 8),
                        child: FaIcon(
                          FontAwesomeIcons.magnifyingGlass,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                    ),
                  ),
                ),
                _FilterChipButton(
                  label: '${AppStrings.of(context).allShort} (${products.length})',
                  selected: _selectedCategoryId == null,
                  onTap: () => setState(() => _selectedCategoryId = null),
                ),
                for (final c in categories)
                  _FilterChipButton(
                    label: c.isActive ? c.name : '${c.name} (Nonaktif)',
                    selected: _selectedCategoryId == c.id,
                    onTap: () => setState(() => _selectedCategoryId = c.id),
                  ),
              ],
            ),

          SizedBox(height: isCompact ? 12 : 16),

          // Product Dual Pricing Table / Mobile Cards
          Expanded(
            child: filtered.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Center(
                      child: Text(
                        'Belum ada menu pada filter ini.',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  )
                : isCompact
                    ? ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final item = filtered[idx];
                          final p = item.product;
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.name,
                                            style: AppTextStyles.bodySemiBold,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.categoryName,
                                            style: AppTextStyles.caption,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusPill(
                                      label: p.stock <= 0
                                          ? 'Habis'
                                          : 'Stok ${p.stock}',
                                      tone: p.stock <= 0
                                          ? StatusTone.danger
                                          : p.stock <= 3
                                              ? StatusTone.warning
                                              : StatusTone.success,
                                      tabular: true,
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Dine In ${formatRupiah(p.priceDineIn)} · Online ${formatRupiah(p.priceOnline)}',
                                        style: AppTextStyles.numericCaption,
                                      ),
                                    ),
                                    Switch(
                                      value: p.isActive,
                                      onChanged: (val) async {
                                        await ref
                                            .read(catalogRepositoryProvider)
                                            .toggleProductActive(p.id, val);
                                      },
                                    ),
                                    const SizedBox(width: 4),
                                    TouchButton(
                                      label: 'Edit',
                                      icon: FontAwesomeIcons.pen,
                                      variant: TouchButtonVariant.outline,
                                      minHeight: 36,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      onPressed: () => _openProductDrawer(
                                        categories,
                                        existing: p,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    IconButton(
                                      tooltip: 'Hapus',
                                      constraints:
                                          const BoxConstraints.tightFor(
                                        width: 34,
                                        height: 34,
                                      ),
                                      padding: EdgeInsets.zero,
                                      icon: const FaIcon(
                                        FontAwesomeIcons.trash,
                                        size: 14,
                                        color: AppColors.danger,
                                      ),
                                      onPressed: () => _deleteProduct(p),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minWidth: constraints.maxWidth,
                                  ),
                                  child: DataTable(
                                    columnSpacing: 28,
                                    horizontalMargin: 20,
                            headingRowColor: const WidgetStatePropertyAll(
                              AppColors.surfaceHover,
                            ),
                            dataRowMinHeight: 58,
                            dataRowMaxHeight: 68,
                            columns: [
                              const DataColumn(label: Text('Menu')),
                              DataColumn(
                                label: Text(AppStrings.of(context).isEn
                                    ? 'Category'
                                    : 'Kategori'),
                              ),
                              DataColumn(
                                label: Text(AppStrings.of(context).isEn
                                    ? 'Stock'
                                    : 'Stok'),
                                numeric: true,
                              ),
                              DataColumn(
                                label: Text(AppStrings.of(context).isEn
                                    ? 'Dine In Price'
                                    : 'Harga Dine In'),
                                numeric: true,
                              ),
                              DataColumn(
                                label: Text(AppStrings.of(context).isEn
                                    ? 'Online Price'
                                    : 'Harga Online'),
                                numeric: true,
                              ),
                              DataColumn(
                                label: Text(AppStrings.of(context).active),
                              ),
                              DataColumn(
                                label: Text(AppStrings.of(context).isEn
                                    ? 'Action'
                                    : 'Aksi'),
                              ),
                            ],
                            rows: [
                              for (final item in filtered)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      SizedBox(
                                        width: 230,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.product.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.bodySemiBold,
                                            ),
                                            if (item.product.description
                                                .isNotEmpty)
                                              Text(
                                                item.product.description,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.caption,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      StatusPill(label: item.categoryName),
                                    ),
                                    DataCell(
                                      StatusPill(
                                        label: item.product.stock == 0
                                            ? 'Habis (0)'
                                            : '${item.product.stock}',
                                        tone: item.product.stock == 0
                                            ? StatusTone.danger
                                            : item.product.stock <= 3
                                                ? StatusTone.warning
                                                : StatusTone.neutral,
                                        tabular: true,
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatRupiah(item.product.priceDineIn),
                                        style: AppTextStyles.priceSmall.copyWith(
                                          color: AppColors.brandPrimary,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatRupiah(item.product.priceOnline),
                                        style: AppTextStyles.priceSmall.copyWith(
                                          color: AppColors.online,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Switch(
                                        value: item.product.isActive,
                                        onChanged: (val) async {
                                          await ref
                                              .read(catalogRepositoryProvider)
                                              .toggleProductActive(
                                                item.product.id,
                                                val,
                                              );
                                        },
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TouchButton(
                                            label: 'Edit',
                                            icon: FontAwesomeIcons.pen,
                                            variant: TouchButtonVariant.outline,
                                            minHeight: 38,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            onPressed: () => _openProductDrawer(
                                              categories,
                                              existing: item.product,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          IconButton(
                                            tooltip: 'Hapus',
                                            icon: const FaIcon(
                                              FontAwesomeIcons.trash,
                                              size: 14,
                                              color: AppColors.danger,
                                            ),
                                            onPressed: () =>
                                                _deleteProduct(item.product),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductFormDrawer extends ConsumerStatefulWidget {
  const _ProductFormDrawer({
    required this.categories,
    this.existing,
    required this.onSaved,
  });

  final List<Category> categories;
  final Product? existing;
  final ValueChanged<String> onSaved;

  @override
  ConsumerState<_ProductFormDrawer> createState() => _ProductFormDrawerState();
}

class _ProductFormDrawerState extends ConsumerState<_ProductFormDrawer> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _dineInCtrl;
  late final TextEditingController _onlineCtrl;
  late int _categoryId;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _stockCtrl = TextEditingController(text: (e?.stock ?? 0).toString());
    _dineInCtrl =
        TextEditingController(text: e != null ? e.priceDineIn.toString() : '');
    _onlineCtrl =
        TextEditingController(text: e != null ? e.priceOnline.toString() : '');
    _categoryId = e?.categoryId ?? widget.categories.first.id;
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _stockCtrl.dispose();
    _dineInCtrl.dispose();
    _onlineCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final repo = ref.read(catalogRepositoryProvider);
      final dineIn = parseRupiahInput(_dineInCtrl.text);
      final online = parseRupiahInput(_onlineCtrl.text);
      final stock = parseRupiahInput(_stockCtrl.text);

      if (widget.existing == null) {
        await repo.createProduct(
          categoryId: _categoryId,
          name: _nameCtrl.text,
          description: _descCtrl.text,
          priceDineIn: dineIn,
          priceOnline: online,
          stock: stock,
          isActive: _isActive,
        );
        widget.onSaved('Menu "${_nameCtrl.text.trim()}" berhasil ditambahkan.');
      } else {
        await repo.updateProduct(
          id: widget.existing!.id,
          categoryId: _categoryId,
          name: _nameCtrl.text,
          description: _descCtrl.text,
          priceDineIn: dineIn,
          priceOnline: online,
          stock: stock,
          isActive: _isActive,
        );
        widget.onSaved('Menu "${_nameCtrl.text.trim()}" berhasil diperbarui.');
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 18, 14, 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isEdit
                        ? (AppStrings.of(context).isEn
                            ? 'Edit Menu'
                            : 'Edit Menu')
                        : (AppStrings.of(context).isEn
                            ? 'Add New Menu'
                            : 'Tambah Menu Baru'),
                    style: AppTextStyles.h2,
                  ),
                ),
                IconButton(
                  icon: const FaIcon(
                    FontAwesomeIcons.xmark,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppStrings.of(context).isEn ? 'Menu Name' : 'Nama Menu',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        hintText: AppStrings.of(context).isEn
                            ? 'e.g. Iced Caramel Latte'
                            : 'Contoh: Kopi Susu Seporsi',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? (AppStrings.of(context).isEn
                              ? 'Menu name is required'
                              : 'Nama menu wajib diisi')
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppStrings.of(context).isEn ? 'Category' : 'Kategori',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: _categoryId,
                      items: [
                        for (final c in widget.categories)
                          DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _categoryId = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppStrings.of(context).isEn
                          ? 'Short Description (Optional)'
                          : 'Deskripsi Singkat (Opsional)',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: AppStrings.of(context).isEn
                            ? 'Flavor notes or portion size'
                            : 'Keterangan rasa atau ukuran porsi',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.of(context).isEn
                                    ? 'Dine In Price (Rp)'
                                    : 'Harga Dine In (Rp)',
                                style: AppTextStyles.captionMedium,
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _dineInCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTextStyles.numericBody,
                                decoration: const InputDecoration(
                                  hintText: '12000',
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? (AppStrings.of(context).isEn
                                        ? 'Required'
                                        : 'Wajib diisi')
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.of(context).isEn
                                    ? 'Online Price (Rp)'
                                    : 'Harga Online (Rp)',
                                style: AppTextStyles.captionMedium.copyWith(
                                  color: AppColors.online,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _onlineCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTextStyles.numericBody,
                                decoration: const InputDecoration(
                                  hintText: '15000',
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? (AppStrings.of(context).isEn
                                        ? 'Required'
                                        : 'Wajib diisi')
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppStrings.of(context).isEn
                          ? 'Available Stock'
                          : 'Stok Tersedia',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _stockCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: AppTextStyles.numericBody,
                      decoration: const InputDecoration(hintText: '0'),
                      validator: (v) => (v == null || v.isEmpty)
                          ? (AppStrings.of(context).isEn
                              ? 'Stock is required'
                              : 'Stok wajib diisi')
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHover,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.of(context).isEn
                                      ? 'Active Status'
                                      : 'Status Aktif',
                                  style: AppTextStyles.bodySemiBold,
                                ),
                                Text(
                                  AppStrings.of(context).isEn
                                      ? 'Show this menu on the cashier screen'
                                      : 'Tampilkan menu ini di layar kasir',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _isActive,
                            onChanged: (v) => setState(() => _isActive = v),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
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
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TouchButton(
                    label: AppStrings.of(context).cancel,
                    variant: TouchButtonVariant.outline,
                    expanded: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TouchButton(
                    label: isEdit ? (AppStrings.of(context).isEn ? 'Save Changes' : 'Simpan Perubahan') : (AppStrings.of(context).isEn ? 'Save Menu' : 'Simpan Menu'),
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.accent,
                    expanded: true,
                    loading: _saving,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryManagerDialog extends ConsumerStatefulWidget {
  const _CategoryManagerDialog();

  @override
  ConsumerState<_CategoryManagerDialog> createState() =>
      _CategoryManagerDialogState();
}

class _CategoryManagerDialogState
    extends ConsumerState<_CategoryManagerDialog> {
  final _newNameCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _newNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCategory() async {
    final isEn = AppStrings.of(context).isEn;
    setState(() => _error = null);
    if (_newNameCtrl.text.trim().isEmpty) {
      setState(
        () => _error = isEn
            ? 'Category name is required.'
            : 'Nama kategori wajib diisi.',
      );
      return;
    }
    try {
      await ref
          .read(catalogRepositoryProvider)
          .createCategory(_newNameCtrl.text);
      _newNameCtrl.clear();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _renameCategory(Category cat) async {
    final ctrl = TextEditingController(text: cat.name);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.of(context).isEn
                      ? 'Rename Category'
                      : 'Ubah Nama Kategori',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: AppStrings.of(context).isEn
                        ? 'Category name'
                        : 'Nama kategori',
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: AppStrings.of(context).cancel,
                      variant: TouchButtonVariant.outline,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 8),
                    TouchButton(
                      label: AppStrings.of(context).save,
                      variant: TouchButtonVariant.accent,
                      onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (saved == null) return;
    try {
      await ref.read(catalogRepositoryProvider).updateCategory(
            id: cat.id,
            name: saved,
            isActive: cat.isActive,
          );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _deleteCategory(Category cat) async {
    final isEn = AppStrings.of(context).isEn;
    final ok = await showConfirmDialog(
      context,
      title: isEn
          ? 'Delete Category "${cat.name}"?'
          : 'Hapus Kategori "${cat.name}"?',
      message: isEn
          ? 'A category can only be permanently deleted when it has no products.'
          : 'Kategori hanya dapat dihapus permanen jika sudah tidak memiliki produk.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteCategory(cat.id);
      if (mounted) setState(() => _error = null);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(_allCategoriesProvider).value ?? const [];
    final compact = isCompactMobileContext(context);

    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.of(context).isEn
                          ? 'Manage Categories'
                          : 'Kelola Kategori',
                      style: AppTextStyles.h2,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newNameCtrl,
                      decoration: InputDecoration(
                        hintText: compact
                            ? (AppStrings.of(context).isEn
                                ? 'New category name...'
                                : 'Nama kategori baru...')
                            : (AppStrings.of(context).isEn
                                ? 'Add new category (e.g. Snacks)...'
                                : 'Tambah kategori baru (mis. Snack)...'),
                      ),
                      onSubmitted: (_) => _addCategory(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TouchButton(
                    label: AppStrings.of(context).isEn ? 'Add' : 'Tambah',
                    icon: FontAwesomeIcons.plus,
                    variant: TouchButtonVariant.accent,
                    padding: compact
                        ? const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          )
                        : const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                    onPressed: _addCategory,
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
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
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, idx) {
                    final cat = categories[idx];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(
                        cat.name,
                        style: AppTextStyles.bodySemiBold,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        cat.isActive
                            ? (AppStrings.of(context).isEn
                                ? 'Active on Cashier'
                                : 'Aktif di Kasir')
                            : (AppStrings.of(context).isEn
                                ? 'Inactive'
                                : 'Nonaktif'),
                        style: AppTextStyles.caption,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: compact ? 0.85 : 1.0,
                            child: Switch(
                              value: cat.isActive,
                              onChanged: (val) async {
                                await ref
                                    .read(catalogRepositoryProvider)
                                    .updateCategory(
                                      id: cat.id,
                                      name: cat.name,
                                      isActive: val,
                                    );
                              },
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ubah nama',
                            constraints: compact
                                ? const BoxConstraints.tightFor(
                                    width: 34,
                                    height: 34,
                                  )
                                : null,
                            padding: compact ? EdgeInsets.zero : null,
                            icon: const FaIcon(
                              FontAwesomeIcons.pen,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: () => _renameCategory(cat),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            constraints: compact
                                ? const BoxConstraints.tightFor(
                                    width: 34,
                                    height: 34,
                                  )
                                : null,
                            padding: compact ? EdgeInsets.zero : null,
                            icon: const FaIcon(
                              FontAwesomeIcons.trash,
                              size: 14,
                              color: AppColors.danger,
                            ),
                            onPressed: () => _deleteCategory(cat),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.captionMedium.copyWith(
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
