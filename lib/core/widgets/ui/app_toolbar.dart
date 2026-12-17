import 'package:flutter/material.dart';

import 'package:f2c/core/theme/app_tokens.dart';

/// Search input styled for toolbars.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.onChanged,
    this.hintText = 'Search…',
    this.onClear,
    this.autofocus = false,
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String hintText;

  /// When set (and [controller] is given), a clear button is shown while the
  /// field has text.
  final VoidCallback? onClear;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    Widget? suffix;
    if (controller != null && onClear != null) {
      suffix = ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller!,
        builder: (context, value, _) => value.text.isEmpty
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close, size: 18),
                onPressed: onClear,
              ),
      );
    }

    return TextField(
      controller: controller,
      onChanged: onChanged,
      autofocus: autofocus,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }
}

/// Toolbar above a list/table: a search box plus filters and actions.
///
/// Wide: `[search (max [searchMaxWidth])] ...... [filters…] [trailing…]`
/// Narrow: search full width, then filters/trailing wrapping beneath.
class AppToolbar extends StatelessWidget {
  const AppToolbar({
    super.key,
    this.search,
    this.filters = const [],
    this.trailing = const [],
    this.searchMaxWidth = 360,
    this.breakpoint = 720,
  });

  final Widget? search;
  final List<Widget> filters;
  final List<Widget> trailing;
  final double searchMaxWidth;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    final items = [...filters, ...trailing];

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < breakpoint;

        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (search != null) search!,
              if (search != null && items.isNotEmpty) const SizedBox(height: AppSpacing.md),
              if (items.isNotEmpty)
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: items,
                ),
            ],
          );
        }

        return Row(
          children: [
            if (search != null)
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: searchMaxWidth),
                  child: search!,
                ),
              ),
            if (search != null) const SizedBox(width: AppSpacing.md),
            if (search == null) const Spacer(),
            if (items.isNotEmpty)
              Expanded(
                flex: search == null ? 0 : 1,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: items,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Selectable pill for quick filters (status tabs etc.).
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.count,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      showCheckmark: false,
      selected: selected,
      onSelected: onSelected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (count != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.neutralSoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
    );
  }
}
