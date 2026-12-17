import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/bulk_product_row.dart';
import 'package:f2c/features/admin/providers/bulk_product_import_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Edits one row of the review table. Works in a narrow (phone) or wide
/// layout; changes are re-validated against the live farmer/category/unit
/// lists when saved.
class BulkRowEditDialog extends ConsumerStatefulWidget {
  const BulkRowEditDialog({super.key, required this.row});

  final BulkProductRow row;

  static Future<void> show(BuildContext context, BulkProductRow row) {
    return showDialog<void>(
      context: context,
      builder: (_) => BulkRowEditDialog(row: row),
    );
  }

  @override
  ConsumerState<BulkRowEditDialog> createState() => _BulkRowEditDialogState();
}

class _BulkRowEditDialogState extends ConsumerState<BulkRowEditDialog> {
  late final _name = TextEditingController(text: widget.row.name);
  late final _displayName = TextEditingController(text: widget.row.displayName);
  late final _price = TextEditingController(text: widget.row.priceText);
  late final _margin = TextEditingController(text: widget.row.marginText);
  late final _stock = TextEditingController(text: widget.row.stockText);
  late final _category = TextEditingController(text: widget.row.category);
  late final _unit = TextEditingController(text: widget.row.unit);
  late final _farmer = TextEditingController(text: widget.row.farmerName);

  @override
  void dispose() {
    for (final c in [
      _name,
      _displayName,
      _price,
      _margin,
      _stock,
      _category,
      _unit,
      _farmer,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    ref.read(bulkImportControllerProvider.notifier).updateRow(
          widget.row.sheetRow,
          (r) => r.copyWith(
            name: _name.text.trim(),
            displayName: _displayName.text.trim(),
            priceText: _price.text.trim(),
            marginText: _margin.text.trim(),
            stockText: _stock.text.trim(),
            category: _category.text.trim(),
            unit: _unit.text.trim(),
            farmerName: _farmer.text.trim(),
          ),
        );
    Navigator.of(context).pop();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    List<String> options = const [],
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: options.isEmpty
            ? null
            : PopupMenuButton<String>(
                tooltip: 'Pick existing',
                icon: const Icon(Icons.arrow_drop_down),
                onSelected: (v) => controller.text = v,
                itemBuilder: (_) => [
                  for (final o in options)
                    PopupMenuItem(value: o, child: Text(o)),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bulkImportControllerProvider);
    final categories = state.categories
        .where((c) => !c.isDeleted)
        .map((c) => c.name)
        .toList()
      ..sort();
    final units = state.units
        .where((u) => !u.isDeleted)
        .map((u) => u.symbol)
        .toSet()
        .toList()
      ..sort();
    final farmers = state.farmers
        .where((f) => !f.isDeleted)
        .map((f) => f.name)
        .toList()
      ..sort();

    return AppDialog(
      title: 'Edit row ${widget.row.sheetRow}',
      subtitle: 'Changes are re-validated when you save',
      icon: Icons.edit_note_outlined,
      maxWidth: 600,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppFormSectionLabel('Product'),
          AppFormGrid(
            minColumnWidth: 200,
            children: [
              AppFormGridItem(
                fullWidth: true,
                child: _field(_name, 'Product name (farmer)'),
              ),
              AppFormGridItem(
                fullWidth: true,
                child: _field(_displayName, 'Display name (customer)'),
              ),
              _field(
                _price,
                'Price (incl. margin)',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
              ),
              _field(
                _margin,
                'Profit margin',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
              ),
              _field(_stock, 'Stock', keyboard: TextInputType.number),
              _field(_unit, 'Unit', options: units),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const AppFormSectionLabel('Category & farmer'),
          AppFormGrid(
            minColumnWidth: 200,
            children: [
              AppFormGridItem(
                fullWidth: true,
                child: _field(_category, 'Category', options: categories),
              ),
              AppFormGridItem(
                fullWidth: true,
                child: _field(
                  _farmer,
                  'Farmer (must exist)',
                  options: farmers,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
