import 'package:f2c/core/shared/logger/app_logger.dart';
import 'package:f2c/core/shared/utils/download/file_download.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/schedule_report_models.dart';
import 'package:f2c/features/admin/providers/schedule_report_providers.dart';
import 'package:f2c/features/admin/services/schedule_report_calculator.dart';
import 'package:f2c/features/admin/services/schedule_report_export.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

enum _DatePreset {
  today('Today'),
  tomorrow('Tomorrow'),
  last7('Last 7 days'),
  thisWeek('This week'),
  thisMonth('This month'),
  lastMonth('Last month'),
  custom('Custom range');

  const _DatePreset(this.label);
  final String label;

  ReportDateRange? range(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (this) {
      case _DatePreset.today:
        return ReportDateRange(today, today);
      case _DatePreset.tomorrow:
        final t = today.add(const Duration(days: 1));
        return ReportDateRange(t, t);
      case _DatePreset.last7:
        return ReportDateRange(today.subtract(const Duration(days: 6)), today);
      case _DatePreset.thisWeek:
        final monday = today.subtract(Duration(days: today.weekday - 1));
        return ReportDateRange(monday, monday.add(const Duration(days: 6)));
      case _DatePreset.thisMonth:
        return ReportDateRange(
          DateTime(today.year, today.month, 1),
          DateTime(today.year, today.month + 1, 0),
        );
      case _DatePreset.lastMonth:
        return ReportDateRange(
          DateTime(today.year, today.month - 1, 1),
          DateTime(today.year, today.month, 0),
        );
      case _DatePreset.custom:
        return null;
    }
  }
}

/// Admin "Reports" menu: per schedule, what was ordered vs packed vs
/// delivered, in four views, with Excel / CSV download.
class ScheduleReportPage extends ConsumerStatefulWidget {
  const ScheduleReportPage({super.key});

  @override
  ConsumerState<ScheduleReportPage> createState() => _ScheduleReportPageState();
}

class _ScheduleReportPageState extends ConsumerState<ScheduleReportPage> {
  static final _dayFormat = DateFormat('dd MMM yyyy');
  static final _money = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  _DatePreset _preset = _DatePreset.thisMonth;
  late ReportDateRange _range = _DatePreset.thisMonth.range(DateTime.now())!;
  ScheduleReportFilters _filters = const ScheduleReportFilters();
  final _searchController = TextEditingController();
  ScheduleReportTab _tab = ScheduleReportTab.items;
  int? _sortColumn;
  bool _sortAscending = true;
  int _rowsPerPage = 25;

  /// Bumped whenever the visible rows change so the table returns to page 1.
  int _tableEpoch = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setFilters(ScheduleReportFilters filters) {
    setState(() {
      _filters = filters;
      _tableEpoch++;
    });
  }

  ScheduleReportFilters _copyFilters({
    Object? hub = _keep,
    Object? schedule = _keep,
    Object? farmerId = _keep,
    Object? category = _keep,
    Object? status = _keep,
    String? search,
    bool? onlyNotFullyDelivered,
  }) {
    final f = _filters;
    return ScheduleReportFilters(
      hub: identical(hub, _keep) ? f.hub : hub as String?,
      schedule: identical(schedule, _keep) ? f.schedule : schedule as String?,
      farmerId: identical(farmerId, _keep) ? f.farmerId : farmerId as String?,
      category: identical(category, _keep) ? f.category : category as String?,
      status: identical(status, _keep) ? f.status : status as OrderStatus?,
      search: search ?? f.search,
      onlyNotFullyDelivered:
          onlyNotFullyDelivered ?? f.onlyNotFullyDelivered,
    );
  }

  Future<void> _selectPreset(_DatePreset preset) async {
    if (preset == _DatePreset.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2023),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: _range.from, end: _range.to),
      );
      if (picked == null || !mounted) return;
      setState(() {
        _preset = _DatePreset.custom;
        _range = ReportDateRange(picked.start, picked.end);
        _tableEpoch++;
      });
      return;
    }
    setState(() {
      _preset = preset;
      _range = preset.range(DateTime.now())!;
      _tableEpoch++;
    });
  }

  void _refresh() {
    ref.invalidate(scheduleReportLinesProvider(_range));
    setState(() => _tableEpoch++);
  }

  void _clearFilters() {
    _searchController.clear();
    _setFilters(const ScheduleReportFilters());
  }

  // ---------------------------------------------------------------------------
  // Download
  // ---------------------------------------------------------------------------

  String get _fileStem {
    final f = DateFormat('yyyyMMdd');
    return 'schedule_report_${f.format(_range.from)}_${f.format(_range.to)}';
  }

  List<MapEntry<String, String>> _filterSummary(List<ReportLine> all) {
    String farmerName(String id) => all
        .firstWhere(
          (l) => l.farmerId == id,
          orElse: () => all.first,
        )
        .farmerName;
    return [
      MapEntry(
        'Delivery dates',
        '${_dayFormat.format(_range.from)} to ${_dayFormat.format(_range.to)}',
      ),
      MapEntry('Hub', _filters.hub ?? 'All'),
      MapEntry('Schedule', _filters.schedule ?? 'All'),
      MapEntry(
        'Farmer',
        _filters.farmerId == null ? 'All' : farmerName(_filters.farmerId!),
      ),
      MapEntry('Category', _filters.category ?? 'All'),
      MapEntry('Order status', _filters.status?.displayName ?? 'All'),
      if (_filters.search.trim().isNotEmpty)
        MapEntry('Search', _filters.search.trim()),
      MapEntry(
        'Only not fully delivered',
        _filters.onlyNotFullyDelivered ? 'Yes' : 'No',
      ),
    ];
  }

  void _download({
    required bool excel,
    required ScheduleReportView view,
    required List<ReportLine> all,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (excel) {
        downloadFile(
          bytes: ScheduleReportExport.workbook(
            view,
            filterSummary: _filterSummary(all),
          ),
          fileName: '$_fileStem.xlsx',
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
      } else {
        downloadFile(
          bytes: ScheduleReportExport.csv(_tab, view),
          fileName: '${_fileStem}_${_tab.fileSlug}.csv',
          mimeType: 'text/csv;charset=utf-8',
        );
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            excel
                ? 'Excel report downloaded (all 4 views).'
                : '${_tab.label} CSV downloaded.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e, st) {
      AppLogger.error('Schedule report download failed', e, st);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Download failed. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(scheduleReportLinesProvider(_range));
    final all = async.valueOrNull ?? const <ReportLine>[];
    final filtered = all.where(_filters.matches).toList();
    final view = ScheduleReportView(filtered);

    final padding = context.pagePadding;
    final gap = context.sectionGap;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Centre the content column on very wide monitors.
        final extra =
            constraints.maxWidth - ResponsiveBreakpoints.contentMaxWidth;
        final side = padding.left + (extra > 0 ? extra / 2 : 0);

        return ListView(
          padding: EdgeInsets.fromLTRB(side, padding.top, side, padding.bottom),
          children: [
            _buildHeader(
              canDownload: filtered.isNotEmpty && !async.isLoading,
              view: view,
              all: all,
            ),
            SizedBox(height: gap),
            _buildFilters(all),
            SizedBox(height: gap),
            ...async.when(
              loading: () => [
                const AppSurface(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.xxl),
                    child: AppLoadingState(message: 'Building report…'),
                  ),
                ),
              ],
              error: (e, _) => [_buildError(e)],
              data: (_) => [
                _buildKpis(view),
                if (view.fallbackLines > 0) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _buildFallbackNotice(view.fallbackLines),
                ],
                SizedBox(height: gap),
                _buildTabs(),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  _buildEmpty(all.isEmpty)
                else
                  _buildTable(view),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader({
    required bool canDownload,
    required ScheduleReportView view,
    required List<ReportLine> all,
  }) {
    return AppPageHeader(
      title: 'Schedule Reports',
      subtitle: 'Ordered vs packed vs delivered, per schedule delivery',
      actions: [
        OutlinedButton.icon(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Refresh'),
        ),
        PopupMenuButton<bool>(
          enabled: canDownload,
          tooltip: canDownload ? 'Download' : 'Nothing to download',
          position: PopupMenuPosition.under,
          onSelected: (excel) =>
              _download(excel: excel, view: view, all: all),
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: true,
              child: ListTile(
                leading: Icon(
                  Icons.table_chart_outlined,
                  color: AppColors.primary,
                ),
                title: Text('Excel (.xlsx)'),
                subtitle: Text('All 4 views + filters, one sheet each'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: false,
              child: ListTile(
                leading: const Icon(
                  Icons.description_outlined,
                  color: AppColors.textSecondary,
                ),
                title: const Text('CSV'),
                subtitle: Text('Current view: ${_tab.label}'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
          // Styled like the theme's primary button; the menu handles taps.
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              color: canDownload ? AppColors.primary : AppColors.neutralSoft,
              borderRadius: AppRadius.mdAll,
              border: canDownload
                  ? null
                  : Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.download_outlined,
                  size: 18,
                  color: canDownload ? Colors.white : AppColors.textMuted,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Download',
                  style: TextStyle(
                    color: canDownload ? Colors.white : AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.expand_more,
                  size: 18,
                  color: canDownload ? Colors.white : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilters(List<ReportLine> all) {
    List<String> distinct(String Function(ReportLine) of) {
      final values = {
        for (final l in all)
          if (of(l).isNotEmpty) of(l),
      }.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return values;
    }

    final farmers = <String, String>{
      for (final l in all)
        if (l.farmerId.isNotEmpty) l.farmerId: l.farmerName,
    };
    final farmerIds = farmers.keys.toList()
      ..sort(
        (a, b) =>
            farmers[a]!.toLowerCase().compareTo(farmers[b]!.toLowerCase()),
      );

    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 560;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _FilterDropdown<_DatePreset>(
                icon: Icons.date_range_outlined,
                value: _preset,
                options: [for (final p in _DatePreset.values) (p, p.label)],
                onChanged: (p) => _selectPreset(p ?? _DatePreset.thisMonth),
                allowNull: false,
              ),
              Material(
                color: AppColors.infoSoft.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.mdAll,
                  side: BorderSide(
                    color: AppColors.info.withValues(alpha: 0.35),
                  ),
                ),
                child: InkWell(
                  customBorder: RoundedRectangleBorder(
                    borderRadius: AppRadius.mdAll,
                  ),
                  onTap: () => _selectPreset(_DatePreset.custom),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_outlined,
                          size: 16,
                          color: AppColors.info,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${_dayFormat.format(_range.from)} – ${_dayFormat.format(_range.to)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.info,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _FilterDropdown<String>(
                icon: Icons.hub_outlined,
                allLabel: 'All Hubs',
                value: _filters.hub,
                options: [for (final h in distinct((l) => l.hubName)) (h, h)],
                onChanged: (v) => _setFilters(_copyFilters(hub: v)),
              ),
              _FilterDropdown<String>(
                icon: Icons.event_note_outlined,
                allLabel: 'All Schedules',
                value: _filters.schedule,
                options: [
                  for (final s in distinct((l) => l.scheduleName)) (s, s),
                ],
                onChanged: (v) => _setFilters(_copyFilters(schedule: v)),
              ),
              _FilterDropdown<String>(
                icon: Icons.agriculture_outlined,
                allLabel: 'All Farmers',
                value: _filters.farmerId,
                options: [for (final id in farmerIds) (id, farmers[id]!)],
                onChanged: (v) => _setFilters(_copyFilters(farmerId: v)),
              ),
              _FilterDropdown<String>(
                icon: Icons.category_outlined,
                allLabel: 'All Categories',
                value: _filters.category,
                options: [for (final c in distinct((l) => l.category)) (c, c)],
                onChanged: (v) => _setFilters(_copyFilters(category: v)),
              ),
              _FilterDropdown<OrderStatus>(
                icon: Icons.flag_outlined,
                allLabel: 'All Statuses',
                value: _filters.status,
                options: [
                  for (final s in OrderStatus.values) (s, s.displayName),
                ],
                onChanged: (v) => _setFilters(_copyFilters(status: v)),
              ),
              SizedBox(
                width: narrow ? double.infinity : 280,
                height: 40,
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => _setFilters(_copyFilters(search: v)),
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Search product, customer, order ID',
                    prefixIcon: Icon(Icons.search, size: 18),
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              FilterChip(
                label: const Text(
                  'Only not fully delivered',
                  style: TextStyle(fontSize: 13),
                ),
                selected: _filters.onlyNotFullyDelivered,
                onSelected: (v) =>
                    _setFilters(_copyFilters(onlyNotFullyDelivered: v)),
              ),
              if (_filters.activeCount > 0)
                TextButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.clear, size: 16),
                  label: Text('Clear filters (${_filters.activeCount})'),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildKpis(ScheduleReportView view) {
    final fulfilment =
        fulfilmentPercent(view.deliveredPaise, view.orderedPaise);
    final kpis = [
      ('Orders', '${view.activeOrderIds.length}', Icons.receipt_long, Colors.blue),
      (
        'Delivered Orders',
        '${view.deliveredOrderIds.length}',
        Icons.check_circle_outline,
        Colors.teal,
      ),
      (
        'Ordered Value',
        _money.format(view.orderedPaise / 100),
        Icons.shopping_cart_outlined,
        Colors.indigo,
      ),
      (
        'Delivered Value',
        _money.format(view.deliveredPaise / 100),
        Icons.local_shipping_outlined,
        Colors.green,
      ),
      (
        'Fulfilment (value)',
        fulfilment == null ? '–' : '${fulfilment.toStringAsFixed(1)}%',
        Icons.percent,
        _fulfilmentColor(fulfilment),
      ),
      (
        'Short-closed Lines',
        '${view.shortClosedLines}',
        Icons.report_gmailerrorred_outlined,
        Colors.orange,
      ),
      (
        'Cancelled Orders',
        '${view.cancelledOrderIds.length}',
        Icons.cancel_outlined,
        Colors.red,
      ),
    ];
    return AppStatGrid(
      minTileWidth: 180,
      spacing: AppSpacing.md,
      children: [
        for (final (label, value, icon, color) in kpis)
          AppStatCard(
            label: label,
            value: value,
            icon: icon,
            color: color,
          ),
      ],
    );
  }

  Widget _buildFallbackNotice(int count) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.warningSoft.withValues(alpha: 0.6),
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, color: AppColors.warning, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '$count item line(s) belong to packed orders that have no bill '
                'line with the original quantity, so their packed quantity is '
                'shown as ordered. They are marked in the Order Lines view.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildTabs() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<ScheduleReportTab>(
          segments: [
            for (final t in ScheduleReportTab.values)
              ButtonSegment(value: t, label: Text(t.label)),
          ],
          selected: {_tab},
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: AppColors.surface,
            selectedBackgroundColor: AppColors.primarySoft,
            selectedForegroundColor: AppColors.primaryHover,
            foregroundColor: AppColors.textSecondary,
            side: const BorderSide(color: AppColors.border),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          onSelectionChanged: (s) => setState(() {
            _tab = s.first;
            _sortColumn = null;
            _sortAscending = true;
            _tableEpoch++;
          }),
        ),
      );

  Widget _buildEmpty(bool noData) => AppSurface(
        child: AppEmptyState(
          icon: Icons.assessment_outlined,
          title: noData
              ? 'No orders with a delivery date in this range.'
              : 'No rows match the selected filters.',
          action: noData
              ? null
              : OutlinedButton(
                  onPressed: _clearFilters,
                  child: const Text('Clear filters'),
                ),
        ),
      );

  Widget _buildError(Object error) => AppSurface(
        child: AppErrorState(
          title: 'Unable to load the report',
          message: error.toString(),
          onRetry: _refresh,
        ),
      );

  // ---------------------------------------------------------------------------
  // Tables
  // ---------------------------------------------------------------------------

  static Color _fulfilmentColor(double? pct) {
    if (pct == null) return Colors.grey;
    if (pct >= 98) return Colors.green;
    if (pct >= 90) return Colors.orange;
    return Colors.red;
  }

  /// Maps the legacy status colours used below to design-system tones.
  static Color? _toneColor(Color? color) =>
      color == null ? null : AppTone.fromColor(color).foreground;

  static DataCell _text(String value, {Color? color, bool bold = false}) =>
      DataCell(
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            color: _toneColor(color) ?? AppColors.textPrimary,
            fontWeight: bold ? FontWeight.w600 : null,
          ),
        ),
      );

  static DataCell _qty(double value, String unit, {Color? color, bool bold = false}) =>
      _text(
        value == 0 ? '–' : ScheduleReportCalculator.formatQuantity(value, unit),
        color: value == 0 ? Colors.grey : color,
        bold: bold,
      );

  static DataCell _balance(double value, String unit) {
    if (value == 0) return _text('0', color: Colors.green);
    final text = ScheduleReportCalculator.formatQuantity(value.abs(), unit);
    return value > 0
        ? _text(text, color: Colors.red, bold: true)
        : _text('+$text extra', color: Colors.blue);
  }

  static DataCell _pct(double? value) => DataCell(
        Text(
          value == null ? '–' : '${value.toStringAsFixed(1)}%',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: _toneColor(_fulfilmentColor(value)),
          ),
        ),
      );

  DataCell _amount(double value) => _text(_money.format(value));

  static DataCell _status(OrderStatus status) {
    final color = Color(
      int.parse(status.statusColor.substring(1), radix: 16) | 0xFF000000,
    );
    return DataCell(
      AppStatusBadge(
        label: status.displayName,
        tone: AppTone(color, color.withValues(alpha: 0.12)),
      ),
    );
  }

  Widget _buildTable(ScheduleReportView view) {
    switch (_tab) {
      case ScheduleReportTab.summary:
        return _table<ScheduleSummaryRow>(
          rows: view.summary,
          footer: '${view.summary.length} schedule deliveries',
          columns: [
            _Col('Delivery Date', (r) => r.deliveryDate, (r) => _text(_dayFormat.format(r.deliveryDate))),
            _Col('Schedule', (r) => r.scheduleName.toLowerCase(), (r) => _text(r.scheduleName, bold: true)),
            _Col('Hub', (r) => r.hubs.join(','), (r) => _text((r.hubs.toList()..sort()).join(', '))),
            _Col('Orders', (r) => r.orderCount, (r) => _text('${r.orderCount}'), numeric: true),
            _Col('In Progress', (r) => r.inProgressOrders, (r) => _text('${r.inProgressOrders}'), numeric: true),
            _Col('Out for Delivery', (r) => r.outForDeliveryOrders, (r) => _text('${r.outForDeliveryOrders}'), numeric: true),
            _Col('Delivered', (r) => r.deliveredOrders, (r) => _text('${r.deliveredOrders}', color: Colors.teal), numeric: true),
            _Col('Cancelled', (r) => r.cancelledOrders, (r) => _text('${r.cancelledOrders}', color: r.cancelledOrders > 0 ? Colors.red : null), numeric: true),
            _Col('Products', (r) => r.productCount, (r) => _text('${r.productCount}'), numeric: true),
            _Col('Short-closed', (r) => r.shortClosedLines, (r) => _text('${r.shortClosedLines}', color: r.shortClosedLines > 0 ? Colors.orange : null), numeric: true),
            _Col('Ordered ₹', (r) => r.orderedPaise, (r) => _amount(r.orderedAmount), numeric: true),
            _Col('Delivered ₹', (r) => r.deliveredPaise, (r) => _amount(r.deliveredAmount), numeric: true),
            _Col('Fulfilment', (r) => r.fulfilment ?? -1, (r) => _pct(r.fulfilment), numeric: true),
          ],
        );
      case ScheduleReportTab.items:
        return _table<ItemReportRow>(
          rows: view.items,
          footer: '${view.items.length} item rows · quantities are per unit '
              '(e.g. "3 × 250g" = three 250 g packs)',
          columns: [
            _Col('Delivery Date', (r) => r.deliveryDate, (r) => _text(_dayFormat.format(r.deliveryDate))),
            _Col('Schedule', (r) => r.scheduleName.toLowerCase(), (r) => _text(r.scheduleName)),
            _Col('Product', (r) => r.productName.toLowerCase(), (r) => _text(r.productName, bold: true)),
            _Col('Category', (r) => r.category.toLowerCase(), (r) => _text(r.category)),
            _Col('Farmer', (r) => r.farmerName.toLowerCase(), (r) => _text(r.farmerName)),
            _Col('Orders', (r) => r.orderCount, (r) => _text('${r.orderCount}'), numeric: true),
            _Col('Ordered', (r) => r.orderedMilli, (r) => _qty(r.ordered, r.unit, bold: true), numeric: true),
            _Col('Packed', (r) => r.packedMilli, (r) => _qty(r.packed, r.unit), numeric: true),
            _Col('Out for Delivery', (r) => r.outForDeliveryMilli, (r) => _qty(r.outForDelivery, r.unit, color: Colors.deepOrange), numeric: true),
            _Col('Delivered', (r) => r.deliveredMilli, (r) => _qty(r.delivered, r.unit, color: Colors.teal, bold: true), numeric: true),
            _Col('Short-closed', (r) => r.shortClosedMilli, (r) => _qty(r.shortClosed, r.unit, color: Colors.orange), numeric: true),
            _Col('Balance', (r) => r.balanceMilli, (r) => _balance(r.balance, r.unit), numeric: true),
            _Col('Fulfilment', (r) => r.fulfilment ?? -1, (r) => _pct(r.fulfilment), numeric: true),
            _Col('Cancelled', (r) => r.cancelledMilli, (r) => _qty(r.cancelled, r.unit, color: Colors.red), numeric: true),
            _Col('Ordered ₹', (r) => r.orderedPaise, (r) => _amount(r.orderedAmount), numeric: true),
            _Col('Delivered ₹', (r) => r.deliveredPaise, (r) => _amount(r.deliveredAmount), numeric: true),
          ],
        );
      case ScheduleReportTab.farmers:
        return _table<FarmerReportRow>(
          rows: view.farmers,
          footer: '${view.farmers.length} farmer rows · compared by value, '
              'since different products have different units',
          columns: [
            _Col('Delivery Date', (r) => r.deliveryDate, (r) => _text(_dayFormat.format(r.deliveryDate))),
            _Col('Schedule', (r) => r.scheduleName.toLowerCase(), (r) => _text(r.scheduleName)),
            _Col('Farmer', (r) => r.farmerName.toLowerCase(), (r) => _text(r.farmerName, bold: true)),
            _Col('Products', (r) => r.productCount, (r) => _text('${r.productCount}'), numeric: true),
            _Col('Orders', (r) => r.orderCount, (r) => _text('${r.orderCount}'), numeric: true),
            _Col('Item Lines', (r) => r.itemLines, (r) => _text('${r.itemLines}'), numeric: true),
            _Col('Delivered Lines', (r) => r.deliveredLines, (r) => _text('${r.deliveredLines}', color: Colors.teal), numeric: true),
            _Col('Short-closed', (r) => r.shortClosedLines, (r) => _text('${r.shortClosedLines}', color: r.shortClosedLines > 0 ? Colors.orange : null), numeric: true),
            _Col('Ordered ₹', (r) => r.orderedPaise, (r) => _amount(r.orderedAmount), numeric: true),
            _Col('Delivered ₹', (r) => r.deliveredPaise, (r) => _amount(r.deliveredAmount), numeric: true),
            _Col('Fulfilment', (r) => r.fulfilment ?? -1, (r) => _pct(r.fulfilment), numeric: true),
          ],
        );
      case ScheduleReportTab.orderLines:
        return _table<ReportLine>(
          rows: view.lines,
          footer: '${view.lines.length} order lines',
          columns: [
            _Col('Delivery Date', (r) => r.deliveryDate, (r) => _text(_dayFormat.format(r.deliveryDate))),
            _Col('Schedule', (r) => r.scheduleName.toLowerCase(), (r) => _text(r.scheduleName)),
            _Col('Order ID', (r) => r.orderId, (r) => DataCell(SelectableText(r.orderId, style: const TextStyle(fontSize: 12)))),
            _Col('Customer', (r) => r.customerName.toLowerCase(), (r) => _text(r.customerName)),
            _Col('Apartment', (r) => r.apartmentName.toLowerCase(), (r) => _text(r.apartmentName)),
            _Col('Status', (r) => r.status.index, (r) => _status(r.status)),
            _Col('Product', (r) => r.productName.toLowerCase(), (r) => _text(r.productName, bold: true)),
            _Col('Farmer', (r) => r.farmerName.toLowerCase(), (r) => _text(r.farmerName)),
            _Col(
              'Ordered',
              (r) => r.isCancelled ? r.cancelledMilli : r.orderedMilli,
              (r) => r.isCancelled
                  ? _qty(r.cancelled, r.unit, color: Colors.red)
                  : DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ScheduleReportCalculator.formatQuantity(r.ordered, r.unit),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          if (r.orderedFromFallback)
                            const Tooltip(
                              message: 'Original quantity not found on the bill; '
                                  'packed quantity shown.',
                              child: Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(Icons.info_outline, size: 14, color: Colors.amber),
                              ),
                            ),
                        ],
                      ),
                    ),
              numeric: true,
            ),
            _Col('Packed', (r) => r.packedMilli, (r) => _qty(r.packed, r.unit), numeric: true),
            _Col('Delivered', (r) => r.deliveredMilli, (r) => _qty(r.delivered, r.unit, color: Colors.teal, bold: true), numeric: true),
            _Col('Short-closed', (r) => r.shortClosedMilli, (r) => _qty(r.shortClosed, r.unit, color: Colors.orange), numeric: true),
            _Col('Balance', (r) => r.balanceMilli, (r) => r.isCancelled ? _text('–', color: Colors.grey) : _balance(r.balance, r.unit), numeric: true),
            _Col('Ordered ₹', (r) => r.orderedPaise, (r) => _amount(r.orderedAmount), numeric: true),
            _Col('Delivered ₹', (r) => r.deliveredPaise, (r) => _amount(r.deliveredAmount), numeric: true),
            _Col('Short-close Reason', (r) => r.shortCloseReason ?? '', (r) => _text(r.shortCloseReason ?? '')),
          ],
        );
    }
  }

  Widget _table<T>({
    required List<T> rows,
    required List<_Col<T>> columns,
    required String footer,
  }) {
    final sorted = [...rows];
    final sortIndex = _sortColumn;
    if (sortIndex != null && sortIndex < columns.length) {
      final key = columns[sortIndex].sortKey;
      sorted.sort((a, b) {
        final c = Comparable.compare(key(a), key(b));
        return _sortAscending ? c : -c;
      });
    }
    const pageSizes = [10, 25, 50, 100];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Theme(
          data: Theme.of(context).copyWith(
            cardTheme: CardThemeData(
              elevation: 0,
              margin: EdgeInsets.zero,
              color: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.lgAll,
                side: const BorderSide(color: AppColors.border),
              ),
            ),
            dataTableTheme: DataTableThemeData(
              headingRowColor:
                  const WidgetStatePropertyAll(AppColors.surfaceMuted),
              headingTextStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
              dividerThickness: 1,
              dataRowColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.hovered)
                    ? AppColors.surfaceMuted
                    : null,
              ),
            ),
            dividerTheme: const DividerThemeData(
              color: AppColors.border,
              thickness: 1,
            ),
          ),
          child: PaginatedDataTable(
            key: ValueKey('$_tab-$_tableEpoch-$_sortColumn-$_sortAscending'),
            rowsPerPage: _rowsPerPage,
            availableRowsPerPage: pageSizes,
            onRowsPerPageChanged: (v) {
              if (v != null) setState(() => _rowsPerPage = v);
            },
            showFirstLastButtons: true,
            columnSpacing: 22,
            horizontalMargin: 14,
            headingRowHeight: 44,
            dataRowMinHeight: 40,
            dataRowMaxHeight: 52,
            sortColumnIndex: sortIndex,
            sortAscending: _sortAscending,
            columns: [
              for (var i = 0; i < columns.length; i++)
                DataColumn(
                  label: Text(
                    columns[i].label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  numeric: columns[i].numeric,
                  onSort: (index, ascending) => setState(() {
                    _sortColumn = index;
                    _sortAscending = ascending;
                  }),
                ),
            ],
            source: _RowsSource<T>(
              sorted,
              (row) => [for (final c in columns) c.cell(row)],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm, left: AppSpacing.xs),
          child: Text(
            footer,
            style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
          ),
        ),
      ],
    );
  }
}

const Object _keep = Object();

class _Col<T> {
  const _Col(this.label, this.sortKey, this.cell, {this.numeric = false});

  final String label;
  final Comparable<dynamic> Function(T row) sortKey;
  final DataCell Function(T row) cell;
  final bool numeric;
}

class _RowsSource<T> extends DataTableSource {
  _RowsSource(this._rows, this._cells);

  final List<T> _rows;
  final List<DataCell> Function(T row) _cells;

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    return DataRow.byIndex(index: index, cells: _cells(_rows[index]));
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => _rows.length;

  @override
  int get selectedRowCount => 0;
}

/// Compact dropdown styled like the other admin filter dropdowns. A `null`
/// value means "all" and is offered first as [allLabel] when [allowNull].
class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
    this.allLabel = 'All',
    this.allowNull = true,
  });

  final IconData icon;
  final T? value;
  final List<(T, String)> options;
  final ValueChanged<T?> onChanged;
  final String allLabel;
  final bool allowNull;

  @override
  Widget build(BuildContext context) {
    // Keep a selection that is no longer in the data selectable, so the
    // dropdown never filters on a value it cannot show.
    final entries = <(T?, String)>[
      if (allowNull) (null, allLabel),
      ...options,
      if (value != null && !options.any((o) => o.$1 == value))
        (value, value.toString()),
    ];
    final selected = value != null;
    final active = allowNull && selected;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border.all(
          color: active ? AppColors.primary : AppColors.border,
        ),
        borderRadius: AppRadius.mdAll,
        color: active ? AppColors.primarySubtle : AppColors.surface,
      ),
      child: DropdownButton<T?>(
        value: value,
        underline: const SizedBox(),
        isDense: true,
        borderRadius: AppRadius.mdAll,
        icon: const Icon(Icons.expand_more, size: 18),
        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        items: [
          for (final (v, label) in entries)
            DropdownMenuItem<T?>(
              value: v,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(label, overflow: TextOverflow.ellipsis),
              ),
            ),
        ],
        selectedItemBuilder: (context) => [
          for (final (_, label) in entries)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: active ? AppColors.primary : AppColors.textTertiary,
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(label, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}
