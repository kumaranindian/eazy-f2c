import 'package:flutter/material.dart';

import 'package:f2c/core/theme/app_tokens.dart';

/// One column of an [AppDataTable].
class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cellBuilder,
    this.flex = 1,
    this.width,
    this.alignment = Alignment.centerLeft,
    this.isActions = false,
    this.hideOnMobile = false,
  });

  /// Header text (also used as the field label in the mobile card).
  final String label;
  final Widget Function(BuildContext context, T item) cellBuilder;

  /// Relative width on desktop (ignored if [width] is set).
  final int flex;

  /// Fixed width on desktop.
  final double? width;
  final Alignment alignment;

  /// Action buttons column: rendered as the card footer on mobile.
  final bool isActions;

  /// Leave this column out of the mobile card.
  final bool hideOnMobile;
}

/// Data table that is a real table on wide screens and a list of cards on
/// narrow ones — the standard responsive pattern for admin lists.
///
///  * width >= [cardBreakpoint]: header row + rows. If the width is below
///    [minTableWidth] the table scrolls horizontally instead of squeezing.
///  * width <  [cardBreakpoint]: one card per item. The first column is the
///    card title; the other columns become `label: value` lines; the actions
///    column becomes the card footer. Pass [mobileCardBuilder] to fully
///    customise the card instead.
///
/// With [shrinkWrap] = true the rows are laid out in a Column so the table
/// can live inside a parent scroll view. Otherwise it needs bounded height
/// (e.g. inside `Expanded`) and scrolls itself.
class AppDataTable<T> extends StatelessWidget {
  const AppDataTable({
    super.key,
    required this.items,
    required this.columns,
    this.onRowTap,
    this.mobileCardBuilder,
    this.minTableWidth = 760,
    this.cardBreakpoint = 720,
    this.shrinkWrap = false,
    this.rowHeight,
    this.empty,
    this.isRowSelected,
  });

  final List<T> items;
  final List<AppTableColumn<T>> columns;
  final void Function(T item)? onRowTap;
  final Widget Function(BuildContext context, T item)? mobileCardBuilder;
  final double minTableWidth;
  final double cardBreakpoint;
  final bool shrinkWrap;
  final double? rowHeight;
  final Widget? empty;
  final bool Function(T item)? isRowSelected;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && empty != null) return empty!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < cardBreakpoint) {
          return _buildCards(context);
        }
        return _buildTable(context, width);
      },
    );
  }

  // ---------------------------------------------------------------- table

  Widget _buildTable(BuildContext context, double availableWidth) {
    final tableWidth = availableWidth < minTableWidth ? minTableWidth : availableWidth;

    final header = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          for (final c in columns)
            _cell(
              c,
              Text(
                c.label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
        ],
      ),
    );

    Widget row(int index) {
      final item = items[index];
      final selected = isRowSelected?.call(item) ?? false;
      final content = Container(
        constraints: BoxConstraints(minHeight: rowHeight ?? 56),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySubtle : null,
          border: index == items.length - 1
              ? null
              : const Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            for (final c in columns) _cell(c, c.cellBuilder(context, item)),
          ],
        ),
      );
      if (onRowTap == null) return content;
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onRowTap!(item),
          hoverColor: AppColors.surfaceMuted,
          child: content,
        ),
      );
    }

    final Widget body = shrinkWrap
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [for (var i = 0; i < items.length; i++) row(i)],
          )
        : ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => row(i),
          );

    final table = SizedBox(
      width: tableWidth,
      child: Column(
        mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
        children: [
          header,
          if (shrinkWrap) body else Expanded(child: body),
        ],
      ),
    );

    final surface = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: tableWidth > availableWidth
          ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: table)
          : table,
    );

    return surface;
  }

  Widget _cell(AppTableColumn<T> c, Widget child) {
    final aligned = Align(alignment: c.alignment, child: child);
    if (c.width != null) {
      return SizedBox(width: c.width, child: aligned);
    }
    return Expanded(
      flex: c.flex,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.md),
        child: aligned,
      ),
    );
  }

  // ---------------------------------------------------------------- cards

  Widget _buildCards(BuildContext context) {
    Widget card(int i) {
      final item = items[i];
      return Padding(
        padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : AppSpacing.md),
        child: mobileCardBuilder != null
            ? mobileCardBuilder!(context, item)
            : _defaultCard(context, item),
      );
    }

    if (shrinkWrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < items.length; i++) card(i)],
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) => card(i),
    );
  }

  Widget _defaultCard(BuildContext context, T item) {
    final visible = columns.where((c) => !c.hideOnMobile && !c.isActions).toList();
    final actions = columns.where((c) => c.isActions).toList();
    final selected = isRowSelected?.call(item) ?? false;

    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (visible.isNotEmpty)
            DefaultTextStyle.merge(
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              child: visible.first.cellBuilder(context, item),
            ),
          for (final c in visible.skip(1)) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    c.label,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: c.cellBuilder(context, item),
                  ),
                ),
              ],
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [for (final c in actions) c.cellBuilder(context, item)],
              ),
            ),
          ],
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: selected ? AppColors.primarySubtle : AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: selected ? AppColors.primary : AppColors.border),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: onRowTap == null
          ? content
          : Material(
              color: Colors.transparent,
              child: InkWell(onTap: () => onRowTap!(item), child: content),
            ),
    );
  }
}
