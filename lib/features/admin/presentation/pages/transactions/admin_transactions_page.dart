import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class AdminTransactionsPage extends ConsumerStatefulWidget {
  const AdminTransactionsPage({super.key});

  @override
  ConsumerState<AdminTransactionsPage> createState() => _AdminTransactionsPageState();
}

class _AdminTransactionsPageState extends ConsumerState<AdminTransactionsPage> {
  String _selectedFilter = 'all';
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  Widget build(BuildContext context) {
    final padding = context.pagePadding;

    // One scroll view for the whole tab so the list gets the full height on
    // phones; the header and filters scroll away with the cards.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Centre the content column on very wide monitors.
        final extra = constraints.maxWidth - ResponsiveBreakpoints.contentMaxWidth;
        final side = padding.left + (extra > 0 ? extra / 2 : 0);

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, padding.top, side, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppPageHeader(
                      title: 'Transactions',
                      subtitle: 'Payments collected on delivered orders',
                    ),
                    SizedBox(height: context.sectionGap),
                    _buildFilters(),
                    SizedBox(height: context.sectionGap),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 0, side, padding.bottom),
              sliver: _buildTransactionsList(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFilters() {
    final hasRange = _startDate != null && _endDate != null;

    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.md),
      // Payment filters on the left, date range on the right.
      child: AppToolbar(
        breakpoint: 640,
        searchMaxWidth: 520,
        search: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _buildFilterChip('All', 'all'),
            _buildFilterChip('GPay', 'gpay'),
            _buildFilterChip('Cash', 'cash'),
            _buildFilterChip('Pending', 'pending'),
          ],
        ),
        trailing: [
          OutlinedButton.icon(
            onPressed: _selectDateRange,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(
              hasRange
                  ? '${DateFormat('MMM dd, yyyy').format(_startDate!)} - ${DateFormat('MMM dd, yyyy').format(_endDate!)}'
                  : 'Select Date Range',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (hasRange)
            IconButton(
              tooltip: 'Clear date range',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                setState(() {
                  _startDate = null;
                  _endDate = null;
                });
              },
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedFilter == value;
    return AppFilterChip(
      label: label,
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = value;
        });
      },
    );
  }

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  /// Returns a sliver (the StreamBuilder's builder always yields slivers).
  Widget _buildTransactionsList() {
    Query query = FirebaseFirestore.instance.collection('orders');

    // Apply date filter
    if (_startDate != null && _endDate != null) {
      query = query
          .where('deliveryDate', isGreaterThanOrEqualTo: Timestamp.fromDate(_startDate!))
          .where('deliveryDate', isLessThanOrEqualTo: Timestamp.fromDate(_endDate!));
    }

    // Apply payment method filter
    if (_selectedFilter == 'gpay') {
      query = query.where('paymentMethod', isEqualTo: 'gpay');
    } else if (_selectedFilter == 'cash') {
      query = query.where('paymentMethod', isEqualTo: 'cash');
    } else if (_selectedFilter == 'pending') {
      query = query.where('paymentStatus', isEqualTo: 'pending');
    }

    // Only show delivered orders with payment info
    query = query.where('status', isEqualTo: 'delivered');

    return StreamBuilder<QuerySnapshot>(
      stream: query.orderBy('deliveryDate', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: AppLoadingState(message: 'Loading transactions…'),
          );
        }

        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: AppSurface(
              child: AppErrorState(
                title: 'Unable to load transactions',
                message: 'Error: ${snapshot.error}',
              ),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return SliverToBoxAdapter(child: _buildEmptyState());
        }

        final orders = snapshot.data!.docs;

        return SliverList.builder(
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            return _buildTransactionCard(order);
          },
        );
      },
    );
  }

  Widget _buildTransactionCard(DocumentSnapshot orderDoc) {
    final data = orderDoc.data() as Map<String, dynamic>;
    final customerName = data['customerName'] ?? 'Unknown';
    final apartmentName = data['apartmentName'] ?? 'Unknown';
    final totalAmount = (data['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final paymentMethod = data['paymentMethod'] ?? 'unknown';
    final paymentStatus = data['paymentStatus'] ?? 'pending';
    final deliveryDate = data['deliveryDate'] as Timestamp?;
    final scheduleName = data['scheduleName'] ?? 'Unknown Schedule';
    final hubName = data['hubName'] ?? 'Unknown Hub';
    final deliveryAddress = data['deliveryAddress'] ?? '';

    // Transaction details
    final transactionId = data['transactionId'];
    final transactionReference = data['transactionReference'];
    final transactionScreenshot = data['transactionScreenshot'];
    final transactionVerifiedAt = data['transactionVerifiedAt'] as Timestamp?;
    final transactionVerifiedBy = data['transactionVerifiedBy'];

    final theme = Theme.of(context);

    final transactionDetails = <Widget>[
      if (transactionId != null)
        _buildInfoRow(Icons.receipt_long_outlined, 'Transaction ID', transactionId),
      if (transactionReference != null)
        _buildInfoRow(Icons.confirmation_number_outlined, 'Reference', transactionReference),
      if (transactionScreenshot != null)
        _buildInfoRow(Icons.image_outlined, 'Screenshot', 'Available'),
      if (transactionVerifiedAt != null) ...[
        _buildInfoRow(
          Icons.verified_outlined,
          'Verified At',
          DateFormat('MMM dd, yyyy HH:mm').format(transactionVerifiedAt.toDate()),
        ),
        if (transactionVerifiedBy != null)
          _buildInfoRow(Icons.person_outline, 'Verified By', transactionVerifiedBy),
      ],
    ];

    final viewButton = OutlinedButton.icon(
      onPressed: () => _viewOrderDetails(orderDoc),
      icon: const Icon(Icons.visibility_outlined, size: 18),
      label: const Text('View Order'),
    );
    final showVerify = paymentStatus == 'pending' && paymentMethod == 'gpay';
    final verifyButton = ElevatedButton.icon(
      onPressed: () => _verifyTransaction(orderDoc),
      icon: const Icon(Icons.verified_outlined, size: 18),
      label: const Text('Verify'),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppSurface(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 560;
            final cardPadding = narrow ? AppSpacing.lg : AppSpacing.xl;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header: customer + amount/status
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    cardPadding,
                    cardPadding,
                    cardPadding,
                    AppSpacing.lg,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppAvatar(name: '$customerName'),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              apartmentName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₹${totalAmount.toStringAsFixed(2)}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _buildPaymentStatusBadge(paymentStatus),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Padding(
                  padding: EdgeInsets.all(cardPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppFormGrid(
                        columns: 3,
                        minColumnWidth: 200,
                        runSpacing: AppSpacing.md,
                        children: [
                          _buildInfoRow(
                            Icons.calendar_today_outlined,
                            'Delivery Date',
                            deliveryDate != null
                                ? DateFormat('MMM dd, yyyy').format(deliveryDate.toDate())
                                : 'N/A',
                          ),
                          _buildInfoRow(Icons.schedule_outlined, 'Schedule', scheduleName),
                          _buildInfoRow(Icons.location_on_outlined, 'Hub', hubName),
                          _buildInfoRow(
                            Icons.payment_outlined,
                            'Payment Method',
                            _formatPaymentMethod(paymentMethod),
                          ),
                          _buildInfoRow(
                            Icons.account_balance_wallet_outlined,
                            'Amount',
                            '₹${totalAmount.toStringAsFixed(2)}',
                          ),
                          if (deliveryAddress.isNotEmpty)
                            AppFormGridItem(
                              fullWidth: true,
                              child: _buildInfoRow(
                                Icons.home_outlined,
                                'Delivery Address',
                                deliveryAddress,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      // Transaction Details Section
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const AppFormSectionLabel('Transaction Details'),
                            if (transactionDetails.isEmpty)
                              Text(
                                'No transaction details recorded',
                                style: theme.textTheme.bodySmall,
                              )
                            else
                              AppFormGrid(
                                columns: 3,
                                minColumnWidth: 200,
                                runSpacing: AppSpacing.md,
                                children: transactionDetails,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (narrow)
                        Row(
                          children: [
                            Expanded(child: viewButton),
                            if (showVerify) ...[
                              const SizedBox(width: AppSpacing.md),
                              Expanded(child: verifyButton),
                            ],
                          ],
                        )
                      else
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            viewButton,
                            if (showVerify) verifyButton,
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: AppColors.textTertiary),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentStatusBadge(String status) {
    AppTone tone;
    String displayText;

    switch (status.toLowerCase()) {
      case 'completed':
        tone = AppTone.success;
        displayText = 'Paid';
        break;
      case 'pending':
        tone = AppTone.warning;
        displayText = 'Pending';
        break;
      case 'failed':
        tone = AppTone.error;
        displayText = 'Failed';
        break;
      default:
        tone = AppTone.neutral;
        displayText = status;
    }

    return AppStatusBadge(label: displayText, tone: tone);
  }

  String _formatPaymentMethod(String method) {
    switch (method.toLowerCase()) {
      case 'gpay':
        return 'GPay';
      case 'cash':
        return 'Cash';
      case 'card':
        return 'Card';
      default:
        return method;
    }
  }

  Widget _buildEmptyState() {
    return const AppSurface(
      child: AppEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No transactions found',
        message: 'Try adjusting the filters',
      ),
    );
  }

  void _viewOrderDetails(DocumentSnapshot orderDoc) {
    // TODO: Navigate to order details page
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order details view coming soon')),
    );
  }

  Future<void> _verifyTransaction(DocumentSnapshot orderDoc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify Transaction'),
        content: const Text('Are you sure you want to mark this transaction as verified?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verify'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await orderDoc.reference.update({
          'paymentStatus': 'completed',
          'transactionVerifiedAt': FieldValue.serverTimestamp(),
          'transactionVerifiedBy': 'Admin', // TODO: Use actual admin name
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Transaction verified successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error verifying transaction: $e')),
          );
        }
      }
    }
  }
}
