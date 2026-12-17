import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/farmer_model.dart';
import 'package:f2c/features/admin/models/operational_schedule_model.dart';
import 'package:f2c/features/admin/models/product_model.dart';
import 'package:f2c/features/admin/providers/farmer_providers.dart';
import 'package:f2c/features/admin/providers/product_providers.dart';
import 'package:f2c/features/admin/providers/operational_schedule_providers.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';

class ProductPricing {
  final double price;
  final double profitMargin;

  ProductPricing({required this.price, required this.profitMargin});
}

class UpdateOperationalScheduleDialog extends ConsumerStatefulWidget {
  const UpdateOperationalScheduleDialog({
    super.key,
    required this.schedule,
  });

  final OperationalScheduleModel schedule;

  @override
  ConsumerState<UpdateOperationalScheduleDialog> createState() =>
      _UpdateOperationalScheduleDialogState();
}

class _UpdateOperationalScheduleDialogState
    extends ConsumerState<UpdateOperationalScheduleDialog> {
  final List<ScheduleProductItem> _pendingProducts = [];
  String? _selectedFarmerId;
  final Map<String, ProductPricing> _productPricing = {};
  final Map<String, TextEditingController> _priceControllers = {};
  final Map<String, TextEditingController> _profitControllers = {};
  bool _isUpdating = false;

  @override
  void dispose() {
    _priceControllers.forEach((_, controller) => controller.dispose());
    _profitControllers.forEach((_, controller) => controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final farmersAsync = ref.watch(farmersStreamProvider);
    final productsAsync = ref.watch(productsStreamProvider);

    return AppDialog(
      title: 'Update Schedule',
      subtitle: 'Add farmers & products',
      icon: Icons.event_note_outlined,
      maxWidth: 1040,
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isUpdating || _pendingProducts.isEmpty ? null : _updateSchedule,
          child: _isUpdating
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('Add to Schedule'),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Side-by-side panels need both width and height; short laptop
          // screens fall back to the stacked, scrolling layout.
          final wide =
              constraints.maxWidth >= 760 && constraints.maxHeight >= 600;
          final pad = wide ? AppSpacing.xl : AppSpacing.lg;

          if (wide) {
            return SizedBox(
              height: 620,
              child: Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildScheduleSummary(),
                    const SizedBox(height: AppSpacing.lg),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Left: Existing products
                          Expanded(
                            child: _buildPanel(
                              _buildExistingProductsSection(fill: true),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                          // Right: Add new products
                          Expanded(
                            child: _buildPanel(
                              _buildAddProductsSection(
                                farmersAsync,
                                productsAsync,
                                fill: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // Narrow or short: stack both sections and scroll the whole body.
          return SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildScheduleSummary(),
                const SizedBox(height: AppSpacing.lg),
                _buildPanel(
                  _buildAddProductsSection(
                    farmersAsync,
                    productsAsync,
                    fill: false,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _buildPanel(_buildExistingProductsSection(fill: false)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildScheduleSummary() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: 20,
            color: AppColors.textTertiary,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.schedule.scheduleName,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${widget.schedule.branchName} - ${widget.schedule.hubName}',
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel(Widget child) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _buildPanelHeader({
    required IconData icon,
    required AppTone tone,
    required String title,
    String? subtitle,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: tone.background,
            borderRadius: AppRadius.smAll,
          ),
          child: Icon(icon, size: 18, color: tone.foreground),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExistingProductsSection({required bool fill}) {
    final list = _buildExistingProductsList(fill: fill);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPanelHeader(
          icon: Icons.lock_outline,
          tone: AppTone.neutral,
          title: 'Existing Farmers & Products',
          subtitle:
              'Existing items cannot be removed. Add new items on the right.',
        ),
        const SizedBox(height: AppSpacing.lg),
        if (fill) Expanded(child: list) else list,
      ],
    );
  }

  Widget _buildExistingProductsList({required bool fill}) {
    final products = widget.schedule.products;
    if (products.isEmpty) {
      return const AppEmptyState(
        title: 'No existing products in this schedule',
        icon: Icons.inbox_outlined,
        compact: true,
      );
    }

    final grouped = <String, List<ScheduleProductItem>>{};
    for (final product in products) {
      final farmerName = product.farmerName ?? 'Unknown Farmer';
      grouped.putIfAbsent(farmerName, () => []).add(product);
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.border),
      ),
      child: ListView.builder(
        shrinkWrap: !fill,
        physics: fill ? null : const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: grouped.length,
        itemBuilder: (context, index) {
          final entry = grouped.entries.elementAt(index);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.agriculture_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      entry.key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ...entry.value.map(
                (product) => Padding(
                  padding: const EdgeInsets.only(left: 26, bottom: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.circle,
                        size: 6,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          product.productName,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        '₹${product.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (index < grouped.length - 1) const Divider(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAddProductsSection(
    AsyncValue<List<FarmerModel>> farmersAsync,
    AsyncValue<List<ProductModel>> productsAsync, {
    required bool fill,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPanelHeader(
          icon: Icons.add_circle_outline,
          tone: AppTone.primary,
          title: 'Add New Farmers & Products',
        ),
        const SizedBox(height: AppSpacing.lg),
        farmersAsync.when(
          data: (farmers) {
            final activeFarmers = farmers
                .where((f) => f.isActive && !f.isDeleted)
                .toList();
            return DropdownButtonFormField<String?>(
              value: _selectedFarmerId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select Farmer',
                prefixIcon: Icon(Icons.agriculture_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Choose a farmer'),
                ),
                ...activeFarmers.map((farmer) => DropdownMenuItem(
                  value: farmer.id,
                  child: Text(farmer.name),
                )),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedFarmerId = value;
                  _productPricing.clear();
                });
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => Text(
            'Error: $error',
            style: const TextStyle(color: AppColors.error),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_selectedFarmerId != null)
          productsAsync.when(
            data: (products) {
              final farmerProducts = products
                  .where((p) =>
                      p.farmerId == _selectedFarmerId &&
                      p.isActive &&
                      !p.isDeleted)
                  .toList();

              if (farmerProducts.isEmpty) {
                return const AppEmptyState(
                  title: 'No active products for this farmer',
                  icon: Icons.inventory_2_outlined,
                  compact: true,
                );
              }

              final productList = Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: AppColors.border),
                ),
                child: ListView.builder(
                  shrinkWrap: !fill,
                  physics: fill ? null : const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  itemCount: farmerProducts.length,
                  itemBuilder: (context, index) {
                    final product = farmerProducts[index];
                    final pricing = _productPricing[product.id] ??
                        ProductPricing(
                          price: product.price,
                          profitMargin: product.profitMargin,
                        );
                    final isAlreadyAdded = widget.schedule.products
                        .any((p) => p.productId == product.id);
                    final isPendingAdded = _pendingProducts
                        .any((p) => p.productId == product.id);
                    final isAdded = isAlreadyAdded || isPendingAdded;

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        border: index < farmerProducts.length - 1
                            ? const Border(
                                bottom: BorderSide(color: AppColors.border),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: isAdded
                                        ? AppColors.textMuted
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${product.category} - Base: ₹${product.price.toStringAsFixed(0)}/${product.unit}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                                if (isAdded)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.xs,
                                    ),
                                    child: AppStatusBadge(
                                      label: isPendingAdded
                                          ? 'Already added to pending list'
                                          : 'Already in schedule',
                                      tone: AppTone.warning,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (!isAdded) ...[
                            const SizedBox(width: AppSpacing.sm),
                            SizedBox(
                              width: 76,
                              child: TextField(
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Price',
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                ),
                                controller: _priceControllers.putIfAbsent(
                                  product.id,
                                  () => TextEditingController(
                                    text: pricing.price > 0
                                        ? pricing.price.toStringAsFixed(0)
                                        : '',
                                  ),
                                ),
                                onChanged: (value) {
                                  final price = double.tryParse(value) ?? 0;
                                  setState(() {
                                    _productPricing[product.id] =
                                        ProductPricing(
                                      price: price,
                                      profitMargin: pricing.profitMargin,
                                    );
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            SizedBox(
                              width: 76,
                              child: TextField(
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Profit',
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                ),
                                controller: _profitControllers.putIfAbsent(
                                  product.id,
                                  () => TextEditingController(
                                    text: pricing.profitMargin > 0
                                        ? pricing.profitMargin
                                            .toStringAsFixed(0)
                                        : '',
                                  ),
                                ),
                                onChanged: (value) {
                                  final profit =
                                      double.tryParse(value) ?? 0;
                                  setState(() {
                                    _productPricing[product.id] =
                                        ProductPricing(
                                      price: pricing.price,
                                      profitMargin: profit,
                                    );
                                  });
                                },
                              ),
                            ),
                          ],
                          IconButton(
                            tooltip: 'Add to pending list',
                            icon: Icon(
                              Icons.add_circle,
                              color: isAdded
                                  ? AppColors.textMuted
                                  : AppColors.primary,
                            ),
                            onPressed: isAdded
                                ? null
                                : () => _addProductToPending(product),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );

              final productSection = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Select products and set pricing to add:',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (fill) Expanded(child: productList) else productList,
                ],
              );

              return fill ? Expanded(child: productSection) : productSection;
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Text(
              'Error: $error',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        if (_pendingProducts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Text(
                'Pending Additions',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(width: AppSpacing.sm),
              AppStatusBadge(
                label: '${_pendingProducts.length}',
                tone: AppTone.primary,
                dot: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: AppColors.primarySubtle,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppColors.primarySoft),
            ),
            height: 120,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              itemCount: _pendingProducts.length,
              itemBuilder: (context, index) {
                final product = _pendingProducts[index];
                return ListTile(
                  dense: true,
                  title: Text(
                    product.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '${product.farmerName} - ₹${product.price.toStringAsFixed(0)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(
                      Icons.remove_circle_outline,
                      color: AppColors.error,
                    ),
                    onPressed: () => _removePendingProduct(index),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  void _addProductToPending(ProductModel product) {
    final pricing = _productPricing[product.id];
    if (pricing == null || pricing.price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a price greater than 0'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final farmersAsync = ref.read(farmersStreamProvider);
    final farmers = farmersAsync.value ?? [];
    final farmer = farmers.firstWhere(
      (f) => f.id == product.farmerId,
      orElse: () => FarmerModel(
        id: '',
        name: 'Unknown Farmer',
        phone: '',
        email: '',
        address: '',
        location: '',
        isActive: true,
        isDeleted: false,
        createdAt: DateTime.now(),
        createdBy: '',
      ),
    );

    final newItem = ScheduleProductItem(
      productId: product.id,
      productName: product.name,
      productCategory: product.category,
      quantity: 1,
      price: pricing.price,
      profitMargin: pricing.profitMargin,
      farmerId: product.farmerId,
      farmerName: farmer.name,
    );

    setState(() {
      _pendingProducts.add(newItem);
      _productPricing.remove(product.id);
      _priceControllers.remove(product.id)?.dispose();
      _profitControllers.remove(product.id)?.dispose();
    });
  }

  void _removePendingProduct(int index) {
    setState(() {
      _pendingProducts.removeAt(index);
    });
  }

  Future<void> _updateSchedule() async {
    setState(() => _isUpdating = true);

    try {
      final user = ref.read(currentUserProvider).value;
      if (user == null) {
        setState(() => _isUpdating = false);
        return;
      }

      final updatedProducts = [
        ...widget.schedule.products,
        ..._pendingProducts,
      ];

      final updatedSchedule = widget.schedule.copyWith(
        products: updatedProducts,
        updatedAt: DateTime.now(),
        updatedBy: user.id,
      );

      final repository = ref.read(operationalScheduleRepositoryProvider);
      await repository.updateSchedule(
        widget.schedule.id,
        updatedSchedule,
        user.id,
        user.role,
      );

      ref.invalidate(scheduleStatsProvider);

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Schedule updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUpdating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
