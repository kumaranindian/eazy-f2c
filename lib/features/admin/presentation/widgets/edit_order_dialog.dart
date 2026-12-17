import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/utils/image_url_helper.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/product_model.dart';
import 'package:f2c/features/admin/providers/farmer_providers.dart';
import 'package:f2c/features/admin/providers/product_providers.dart';
import 'package:f2c/features/admin/utils/order_item_utils.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:f2c/features/customer/services/bill_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EditOrderDialog extends ConsumerStatefulWidget {
  final OrderModel order;

  const EditOrderDialog({super.key, required this.order});

  @override
  ConsumerState<EditOrderDialog> createState() => _EditOrderDialogState();
}

class _EditOrderDialogState extends ConsumerState<EditOrderDialog> {
  late List<OrderItem> _items;
  bool _isSaving = false;
  Map<String, String> _farmerNamesById = {};

  @override
  void initState() {
    super.initState();
    _items = List.from(widget.order.items);
  }

  String? _resolveFarmerName(OrderItem item) {
    if (item.farmerName != null && item.farmerName!.isNotEmpty) {
      return item.farmerName;
    }
    if (item.farmerId != null) {
      return _farmerNamesById[item.farmerId];
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsStreamProvider);
    ref.watch(farmersStreamProvider).whenData((farmers) {
      _farmerNamesById = {
        for (final farmer in farmers) farmer.id: farmer.effectiveName,
      };
    });

    final saveButton = ElevatedButton(
      onPressed: _isSaving ? null : _saveChanges,
      child: _isSaving
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text('Save Changes'),
    );

    return AppDialog(
      title: 'Edit Order #${widget.order.id.substring(0, 8).toUpperCase()}',
      subtitle: 'Customer: ${widget.order.customerName}',
      icon: Icons.edit_outlined,
      iconTone: AppTone.info,
      maxWidth: 900,
      onClose: () => Navigator.pop(context),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        saveButton,
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Order Items Section
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order Items',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () => _showAddProductDialog(productsAsync),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Product'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_items.isEmpty)
            Container(
              decoration: BoxDecoration(
                borderRadius: AppRadius.lgAll,
                border: Border.all(color: AppColors.border),
              ),
              child: const AppEmptyState(
                title: 'No items in order',
                icon: Icons.shopping_cart_outlined,
                compact: true,
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final asTable = constraints.maxWidth >= 600;
                return Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.lgAll,
                    border: Border.all(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (asTable) _buildItemsTableHeader(),
                      for (var index = 0; index < _items.length; index++)
                        _buildItemCard(
                          _items[index],
                          index,
                          !asTable,
                        ),
                    ],
                  ),
                );
              },
            ),
          const SizedBox(height: AppSpacing.lg),

          // Summary
          Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: _buildTotals(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotals() {
    Widget line(String label, double value) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Text(
              '₹${value.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          line('Subtotal', _calculateSubtotal()),
          if (widget.order.deliveryCharges > 0)
            line('Delivery Charges', widget.order.deliveryCharges),
          if (widget.order.cleaningCharges > 0)
            line('Cleaning Charges', widget.order.cleaningCharges),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Grand Total',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '₹${_calculateGrandTotal().toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildItemsTableHeader() {
    Widget cell(String text, {TextAlign align = TextAlign.left}) => Text(
          text.toUpperCase(),
          textAlign: align,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: AppColors.textTertiary,
          ),
        );

    return Container(
      color: AppColors.surfaceMuted,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 10,
      ),
      child: Row(
        children: [
          Expanded(flex: 3, child: cell('Product')),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(
            width: _qtyColumnWidth,
            child: cell('Quantity', align: TextAlign.center),
          ),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(width: 80, child: cell('Price', align: TextAlign.right)),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(width: 100, child: cell('Total', align: TextAlign.right)),
          const SizedBox(width: AppSpacing.sm),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  static const double _qtyColumnWidth = 160;

  Widget _buildItemCard(OrderItem item, int index, bool isMobile) {
    // A larger minimum tap target than the icons' visual size, so +/- are
    // comfortable to tap on a touch screen without changing their look.
    const stepButtonConstraints = BoxConstraints(minWidth: 40, minHeight: 40);
    final farmerName = _resolveFarmerName(item);

    final productInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.productName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          item.productCategory,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textTertiary,
          ),
        ),
        if (farmerName != null) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(
                Icons.agriculture_outlined,
                size: 12,
                color: AppColors.primary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  farmerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final quantityControl = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.borderStrong),
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove, size: 18),
            onPressed: () => _decrementQuantity(index),
            padding: const EdgeInsets.all(8),
            constraints: stepButtonConstraints,
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            height: 40,
            child: Text(
              item.formattedQuantity,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 18),
            onPressed: () => _incrementQuantity(index),
            padding: const EdgeInsets.all(8),
            constraints: stepButtonConstraints,
          ),
        ],
      ),
    );

    final removeButton = IconButton(
      icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.error),
      onPressed: () => _removeItem(index),
      tooltip: 'Remove',
    );

    final rowDecoration = BoxDecoration(
      border: index == 0
          ? null
          : const Border(top: BorderSide(color: AppColors.border)),
    );

    if (isMobile) {
      return Container(
        decoration: rowDecoration,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: productInfo),
                removeButton,
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Row(
                children: [
                  quantityControl,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${item.price.toStringAsFixed(2)} each',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Total: ₹${item.totalPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: rowDecoration,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(flex: 3, child: productInfo),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(
            width: _qtyColumnWidth,
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: quantityControl),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),

          // Price
          SizedBox(
            width: 80,
            child: Text(
              '₹${item.price.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),

          // Total
          SizedBox(
            width: 100,
            child: Text(
              '₹${item.totalPrice.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),

          // Remove Button
          removeButton,
        ],
      ),
    );
  }

  void _incrementQuantity(int index) {
    setState(() {
      final item = _items[index];
      _items[index] = item.copyWith(
        quantity: item.quantity + item.quantityIncrement,
      );
    });
  }

  void _decrementQuantity(int index) {
    setState(() {
      final item = _items[index];
      final newQuantity = item.quantity - item.quantityIncrement;
      if (newQuantity > 0) {
        _items[index] = item.copyWith(quantity: newQuantity);
      }
    });
  }

  void _removeItem(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Item'),
        content: Text(
          'Are you sure you want to remove ${_items[index].productName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _items.removeAt(index);
              });
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showAddProductDialog(AsyncValue<List<ProductModel>> productsAsync) {
    productsAsync.when(
      data: (products) {
        showDialog(
          context: context,
          builder: (context) => _AddProductDialog(
            products: products,
            onProductAdded: (product, quantity) {
              setState(() {
                final updated = addProductToOrderItems(
                  _items,
                  product,
                  quantity,
                  farmerName: product.farmerId != null
                      ? _farmerNamesById[product.farmerId]
                      : null,
                );
                _items
                  ..clear()
                  ..addAll(updated);
              });
            },
          ),
        );
      },
      loading: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Loading products...')),
        );
      },
      error: (error, stack) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading products: $error')),
        );
      },
    );
  }

  double _calculateSubtotal() {
    return _items.fold(0.0, (sum, item) => sum + item.totalPrice);
  }

  double _calculateGrandTotal() {
    return _calculateSubtotal() +
        widget.order.deliveryCharges +
        widget.order.cleaningCharges;
  }

  Future<void> _saveChanges() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order must have at least one item'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final orderRef = FirebaseFirestore.instance.collection('orders').doc(widget.order.id);
      final currentUser = FirebaseAuth.instance.currentUser;

      // Backfill any missing farmer names from the farmers collection before
      // persisting, so BillService never has to fall back to "Unknown" for
      // an item whose farmerId we can actually resolve.
      final resolvedItems = _items
          .map((item) => item.farmerName == null || item.farmerName!.isEmpty
              ? item.copyWith(farmerName: _resolveFarmerName(item))
              : item)
          .toList();

      final updatedOrder = widget.order.copyWith(
        items: resolvedItems,
        totalAmount: _calculateSubtotal(),
      );

      // Update the order
      await orderRef.update(updatedOrder.toFirestore());

      // Regenerate the bill with updated order items
      final billService = BillService();
      await billService.regenerateBillFromOrder(
        orderId: widget.order.id,
        updatedOrder: updatedOrder,
        updatedBy: currentUser?.uid ?? 'admin',
      );

      if (!mounted) return;

      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order and bill updated successfully'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating order: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}

class _AddProductDialog extends StatefulWidget {
  final List<ProductModel> products;
  final Function(ProductModel, double) onProductAdded;

  const _AddProductDialog({
    required this.products,
    required this.onProductAdded,
  });

  @override
  State<_AddProductDialog> createState() => _AddProductDialogState();
}

class _AddProductDialogState extends State<_AddProductDialog> {
  ProductModel? _selectedProduct;
  double _quantity = 1.0;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final filteredProducts = widget.products.where((product) {
      if (_searchQuery.isEmpty) return true;
      final query = _searchQuery.toLowerCase();
      return product.displayName.toLowerCase().contains(query) ||
             product.name.toLowerCase().contains(query) ||
             product.category.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    final isMobile = context.isPhone;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search
        AppSearchField(
          onChanged: (value) => setState(() => _searchQuery = value),
          hintText: 'Search products...',
        ),
        const SizedBox(height: AppSpacing.md),

        // Product List
        Expanded(
          child: ListView.builder(
            itemCount: filteredProducts.length,
            itemBuilder: (context, index) {
              final product = filteredProducts[index];
              final isSelected = _selectedProduct?.id == product.id;

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Card(
                  color: isSelected ? AppColors.primarySubtle : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.lgAll,
                    side: BorderSide(
                      color: isSelected ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: product.imageUrl != null
                        ? ClipRRect(
                            borderRadius: AppRadius.mdAll,
                            child: Image.network(
                              ImageUrlHelper.getSafeImageUrl(product.imageUrl),
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 44,
                                height: 44,
                                color: AppColors.neutralSoft,
                                child: const Icon(
                                  Icons.image_not_supported_outlined,
                                  size: 20,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          )
                        : Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.neutralSoft,
                              borderRadius: AppRadius.mdAll,
                            ),
                            child: const Icon(
                              Icons.shopping_bag_outlined,
                              size: 20,
                              color: AppColors.textMuted,
                            ),
                          ),
                    title: Text(
                      product.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${product.category} • ₹${product.price.toStringAsFixed(2)}/${product.unit}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: AppColors.primary)
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedProduct = product;
                        _quantity = 1.0;
                      });
                    },
                  ),
                ),
              );
            },
          ),
        ),

        if (_selectedProduct != null) ...[
          const Divider(),
          const SizedBox(height: AppSpacing.md),
          Builder(builder: (context) {
            final nameAndPrice = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _selectedProduct!.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  '₹${_selectedProduct!.price.toStringAsFixed(2)} per ${_selectedProduct!.unit}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            );

            final quantityStepper = Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.borderStrong),
                borderRadius: AppRadius.mdAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove, size: 18),
                    onPressed: () {
                      setState(() {
                        if (_quantity > 0.25) _quantity -= 0.25;
                      });
                    },
                  ),
                  Text(
                    _quantity.toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, size: 18),
                    onPressed: () {
                      setState(() {
                        _quantity += 0.25;
                      });
                    },
                  ),
                ],
              ),
            );

            final addButton = ElevatedButton(
              onPressed: () {
                widget.onProductAdded(_selectedProduct!, _quantity);
                Navigator.pop(context);
              },
              child: const Text('Add to Order'),
            );

            if (isMobile) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  nameAndPrice,
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      quantityStepper,
                      const Spacer(),
                      addButton,
                    ],
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: nameAndPrice),
                const SizedBox(width: AppSpacing.lg),
                quantityStepper,
                const SizedBox(width: AppSpacing.lg),
                addButton,
              ],
            );
          },
          ),
        ],
      ],
    );

    return AppDialog(
      title: 'Add Product',
      icon: Icons.add_shopping_cart_outlined,
      maxWidth: 600,
      scrollable: false,
      onClose: () => Navigator.pop(context),
      // The product list scrolls inside a fixed-height body on desktop; on
      // phones the full-screen dialog gives it the whole viewport.
      child: isMobile ? content : SizedBox(height: 440, child: content),
    );
  }
}
