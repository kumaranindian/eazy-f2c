import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class ProfitReportPage extends ConsumerStatefulWidget {
  const ProfitReportPage({super.key});

  @override
  ConsumerState<ProfitReportPage> createState() => _ProfitReportPageState();
}

class _ProfitReportPageState extends ConsumerState<ProfitReportPage> {
  DateTime? _startDate;
  DateTime? _endDate;
  String _selectedHub = 'All HUBs';
  bool _isLoading = false;
  List<ProfitData> _profitData = [];

  @override
  void initState() {
    super.initState();
    _applyDateFilter('This Month');
  }

  void _applyDateFilter(String filter) {
    final now = DateTime.now();
    setState(() {
      switch (filter) {
        case 'This Week':
          _startDate = now.subtract(Duration(days: now.weekday - 1));
          _endDate = now.add(Duration(days: 7 - now.weekday));
          break;
        case 'This Month':
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = DateTime(now.year, now.month + 1, 0);
          break;
        case 'This Quarter':
          final quarter = ((now.month - 1) ~/ 3) + 1;
          final startMonth = (quarter - 1) * 3 + 1;
          _startDate = DateTime(now.year, startMonth, 1);
          _endDate = DateTime(now.year, startMonth + 3, 0);
          break;
        case 'This Year':
          _startDate = DateTime(now.year, 1, 1);
          _endDate = DateTime(now.year, 12, 31);
          break;
        case 'Custom':
          break;
      }
    });
    _loadProfitData();
  }

  Future<void> _loadProfitData() async {
    if (_startDate == null || _endDate == null) return;

    setState(() => _isLoading = true);

    try {
      // Fetch orders within date range
      final ordersSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('isDeleted', isEqualTo: false)
          .where('deliveryDate', isGreaterThanOrEqualTo: Timestamp.fromDate(_startDate!))
          .where('deliveryDate', isLessThanOrEqualTo: Timestamp.fromDate(_endDate!))
          .get();

      final orders = ordersSnapshot.docs.map((doc) => OrderModel.fromFirestore(doc)).toList();

      // Group by schedule and delivery date
      final Map<String, ProfitData> profitMap = {};

      for (final order in orders) {
        final scheduleId = order.scheduleId ?? 'no-schedule';
        final scheduleName = order.scheduleName ?? 'No Schedule';
        final deliveryDate = order.deliveryDate ?? order.createdAt;
        final dateKey = DateFormat('yyyy-MM-dd').format(deliveryDate);
        final key = '$scheduleId|$dateKey';

        if (!profitMap.containsKey(key)) {
          profitMap[key] = ProfitData(
            scheduleId: scheduleId,
            scheduleName: scheduleName,
            deliveryDate: deliveryDate,
            revenue: 0.0,
            cost: 0.0,
            profit: 0.0,
            orderCount: 0,
            itemCount: 0,
          );
        }

        final data = profitMap[key]!;
        data.revenue += order.grandTotal;
        data.orderCount += 1;
        data.itemCount += order.items.length;

        // Calculate cost (assuming 70% of revenue as cost - this should be adjusted based on actual cost data)
        // In a real implementation, you would fetch actual product costs from the schedule
        final cost = order.subtotal * 0.7; // 70% cost assumption
        data.cost += cost;
        data.profit = data.revenue - data.cost;
      }

      setState(() {
        _profitData = profitMap.values.toList()
          ..sort((a, b) => b.deliveryDate.compareTo(a.deliveryDate));
      });
    } catch (e) {
      print('Error loading profit data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppPageHeader(
            title: 'Profit Report',
            subtitle: 'Revenue, cost and margin per schedule delivery',
            actions: [
              OutlinedButton.icon(
                onPressed: _loadProfitData,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh'),
              ),
              OutlinedButton.icon(
                onPressed: _exportToCSV,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Export to CSV'),
              ),
            ],
          ),
          SizedBox(height: context.sectionGap),
          _buildFiltersRow(),
          SizedBox(height: context.sectionGap),
          if (_profitData.isNotEmpty) ...[
            _buildSummaryCards(),
            SizedBox(height: context.sectionGap),
          ],
          if (_isLoading)
            const AppSurface(
              child: AppLoadingState(message: 'Generating report…'),
            )
          else
            _buildProfitTable(),
        ],
      ),
    );
  }

  Widget _buildFiltersRow() {
    final dateFilter = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: AppRadius.mdAll,
        color: AppColors.surface,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.date_range_outlined, size: 18, color: AppColors.textTertiary),
          const SizedBox(width: AppSpacing.sm),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedDateFilter(),
              underline: const SizedBox(),
              isDense: true,
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              items: ['This Week', 'This Month', 'This Quarter', 'This Year', 'Custom'].map((filter) {
                return DropdownMenuItem(value: filter, child: Text(filter));
              }).toList(),
              onChanged: (value) {
                if (value == 'Custom') {
                  _showDateRangePicker();
                } else {
                  _applyDateFilter(value!);
                }
              },
            ),
          ),
        ],
      ),
    );

    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.md),
      // Date filters on the left, the report action on the right.
      child: AppToolbar(
        breakpoint: 640,
        searchMaxWidth: 560,
        search: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            dateFilter,
            if (_startDate != null && _endDate != null)
              AppStatusBadge(
                label:
                    '${DateFormat('dd MMM').format(_startDate!)} - ${DateFormat('dd MMM yyyy').format(_endDate!)}',
                tone: AppTone.info,
                icon: Icons.event_outlined,
              ),
          ],
        ),
        trailing: [
          ElevatedButton.icon(
            onPressed: _loadProfitData,
            icon: const Icon(Icons.search, size: 18),
            label: const Text('Generate Report'),
          ),
        ],
      ),
    );
  }

  String _selectedDateFilter() {
    if (_startDate == null || _endDate == null) return 'Custom';
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1);
    final thisQuarter = DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1, 1);
    
    if (_startDate!.isAtSameMomentAs(thisMonth)) return 'This Month';
    if (_startDate!.isAtSameMomentAs(thisQuarter)) return 'This Quarter';
    return 'Custom';
  }

  Widget _buildSummaryCards() {
    if (_profitData.isEmpty) return const SizedBox();

    final totalRevenue = _profitData.fold(0.0, (sum, data) => sum + data.revenue);
    final totalCost = _profitData.fold(0.0, (sum, data) => sum + data.cost);
    final totalProfit = _profitData.fold(0.0, (sum, data) => sum + data.profit);
    final totalOrders = _profitData.fold(0, (sum, data) => sum + data.orderCount);
    final profitMargin = totalRevenue > 0 ? (totalProfit / totalRevenue * 100) : 0.0;

    return AppStatGrid(
      minTileWidth: 190,
      children: [
        AppStatCard(
          label: 'Total Revenue',
          value: '₹${totalRevenue.toStringAsFixed(2)}',
          icon: Icons.trending_up,
          color: Colors.green,
        ),
        AppStatCard(
          label: 'Total Cost',
          value: '₹${totalCost.toStringAsFixed(2)}',
          icon: Icons.trending_down,
          color: Colors.red,
        ),
        AppStatCard(
          label: 'Total Profit',
          value: '₹${totalProfit.toStringAsFixed(2)}',
          icon: Icons.account_balance_wallet_outlined,
          color: Colors.blue,
        ),
        AppStatCard(
          label: 'Profit Margin',
          value: '${profitMargin.toStringAsFixed(1)}%',
          icon: Icons.percent,
          color: Colors.purple,
        ),
        AppStatCard(
          label: 'Total Orders',
          value: totalOrders.toString(),
          icon: Icons.receipt_long_outlined,
          color: Colors.orange,
        ),
      ],
    );
  }

  Widget _buildProfitTable() {
    if (_profitData.isEmpty) {
      return const AppSurface(
        child: AppEmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'No profit data available',
          message: 'Pick a different date range and generate the report again.',
        ),
      );
    }

    const numberStyle = TextStyle(fontSize: 13.5, color: AppColors.textPrimary);

    return AppDataTable<ProfitData>(
      items: _profitData,
      shrinkWrap: true,
      minTableWidth: 820,
      columns: [
        AppTableColumn(
          label: 'Schedule',
          flex: 2,
          cellBuilder: (context, data) => Text(
            data.scheduleName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        AppTableColumn(
          label: 'Delivery Date',
          cellBuilder: (context, data) => Text(
            DateFormat('dd MMM yyyy').format(data.deliveryDate),
            style: numberStyle,
          ),
        ),
        AppTableColumn(
          label: 'Orders',
          alignment: Alignment.centerRight,
          cellBuilder: (context, data) => Text(
            data.orderCount.toString(),
            style: numberStyle,
          ),
        ),
        AppTableColumn(
          label: 'Revenue (₹)',
          alignment: Alignment.centerRight,
          cellBuilder: (context, data) => Text(
            '₹${data.revenue.toStringAsFixed(2)}',
            style: numberStyle.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        AppTableColumn(
          label: 'Cost (₹)',
          alignment: Alignment.centerRight,
          cellBuilder: (context, data) => Text(
            '₹${data.cost.toStringAsFixed(2)}',
            style: numberStyle.copyWith(color: AppColors.error),
          ),
        ),
        AppTableColumn(
          label: 'Profit (₹)',
          alignment: Alignment.centerRight,
          cellBuilder: (context, data) => Text(
            '₹${data.profit.toStringAsFixed(2)}',
            style: numberStyle.copyWith(
              fontWeight: FontWeight.w700,
              color: data.profit >= 0 ? AppColors.success : AppColors.error,
            ),
          ),
        ),
        AppTableColumn(
          label: 'Margin %',
          alignment: Alignment.centerRight,
          cellBuilder: (context, data) => _buildMarginBadge(data),
        ),
      ],
    );
  }

  Widget _buildMarginBadge(ProfitData data) {
    final margin = data.revenue > 0 ? (data.profit / data.revenue * 100) : 0.0;
    final marginColor = margin >= 20 ? Colors.green : margin >= 10 ? Colors.orange : Colors.red;

    return AppStatusBadge.fromColor(
      label: '${margin.toStringAsFixed(1)}%',
      color: marginColor,
      dot: false,
    );
  }

  void _showDateRangePicker() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _loadProfitData();
    }
  }

  void _exportToCSV() {
    if (_profitData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data to export')),
      );
      return;
    }

    final csvBuffer = StringBuffer();
    csvBuffer.writeln('Schedule Name,Delivery Date,Orders,Revenue,Cost,Profit,Margin %');

    for (final data in _profitData) {
      final margin = data.revenue > 0 ? (data.profit / data.revenue * 100) : 0.0;
      csvBuffer.writeln(
        '"${data.scheduleName}",'
        '"${DateFormat('dd MMM yyyy').format(data.deliveryDate)}",'
        '${data.orderCount},'
        '${data.revenue.toStringAsFixed(2)},'
        '${data.cost.toStringAsFixed(2)},'
        '${data.profit.toStringAsFixed(2)},'
        '${margin.toStringAsFixed(1)}%'
      );
    }

    // Download CSV (web implementation)
    // In a real app, you'd use a proper CSV export library
    print('CSV Export:\n${csvBuffer.toString()}');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('CSV export ready (check console for now)')),
    );
  }
}

class ProfitData {
  final String scheduleId;
  final String scheduleName;
  final DateTime deliveryDate;
  double revenue;
  double cost;
  double profit;
  int orderCount;
  int itemCount;

  ProfitData({
    required this.scheduleId,
    required this.scheduleName,
    required this.deliveryDate,
    required this.revenue,
    required this.cost,
    required this.profit,
    required this.orderCount,
    required this.itemCount,
  });
}
