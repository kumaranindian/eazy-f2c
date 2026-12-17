import 'dart:math' as math;

import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/branch_model.dart';
import 'package:f2c/features/admin/models/hub_model.dart';
import 'package:f2c/features/admin/models/operational_schedule_model.dart';
import 'package:f2c/features/admin/models/product_model.dart';
import 'package:f2c/features/admin/providers/apartment_providers.dart';
import 'package:f2c/features/admin/providers/branch_providers.dart';
import 'package:f2c/features/admin/providers/farmer_providers.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/admin/providers/operational_schedule_providers.dart';
import 'package:f2c/features/admin/providers/product_providers.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class ProductPricing {
  final double price;
  final double profitMargin;

  ProductPricing({required this.price, required this.profitMargin});
}

class CreateOperationalScheduleWizard extends ConsumerStatefulWidget {
  const CreateOperationalScheduleWizard({super.key});

  @override
  ConsumerState<CreateOperationalScheduleWizard> createState() =>
      _CreateOperationalScheduleWizardState();
}

class _CreateOperationalScheduleWizardState
    extends ConsumerState<CreateOperationalScheduleWizard> {
  int _currentStep = 0;
  bool _isCreatingSchedule = false;

  // Schedule Name
  String _scheduleName = '';

  // Stage 1: Date, Branch, Hub, Visibility
  DateTime? _selectedDate;
  TimeOfDay? _startTime = const TimeOfDay(hour: 4, minute: 0);
  TimeOfDay? _endTime = const TimeOfDay(hour: 23, minute: 0);
  bool _isFullDay = false;
  String? _selectedBranchId;
  String? _selectedBranchName;
  String? _selectedHubId;
  String? _selectedHubName;
  ScheduleVisibilityScope _visibilityScope = ScheduleVisibilityScope.entireHub;
  List<String> _selectedApartmentIds = [];
  List<String> _selectedApartmentNames = [];

  // Recurrence
  ScheduleRecurrenceType _recurrenceType = ScheduleRecurrenceType.oneTime;
  DateTime? _recurrenceEndDate;
  List<int> _recurrenceDaysOfWeek = []; // 1=Monday, 2=Tuesday, etc.

  // Stage 2: Farmers
  List<String> _selectedFarmerIds = [];
  List<String> _selectedFarmerNames = [];

  // Stage 3: Products
  List<ScheduleProductItem> _selectedProducts = [];
  final Map<String, ProductPricing> _productPricing = {};
  final Map<String, TextEditingController> _priceControllers = {};
  final Map<String, TextEditingController> _profitControllers = {};

  // Stage 4: Delivery Slot
  ScheduleRecurrenceType _deliverySlotType = ScheduleRecurrenceType.oneTime;
  DateTime? _deliveryDate;
  TimeOfDay? _deliveryStartTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay? _deliveryEndTime = const TimeOfDay(hour: 18, minute: 0);
  List<int> _deliveryDaysOfWeek = [];

  // Stage 5: Charges
  double _deliveryCharges = 0.0;
  double _cleaningCharges = 0.0;
  final TextEditingController _deliveryChargesController = TextEditingController();
  final TextEditingController _cleaningChargesController = TextEditingController();

  // Presentation only: labels for the stepper (one per step, 0..6).
  static const List<String> _stepLabels = [
    'Date & Time',
    'Location',
    'Farmers',
    'Products',
    'Delivery',
    'Charges',
    'Review',
  ];

  void _resetFormFields() {
    setState(() {
      _scheduleName = '';
      _selectedDate = null;
      _startTime = null;
      _endTime = null;
      _isFullDay = false;
      _selectedBranchId = null;
      _selectedBranchName = null;
      _selectedHubId = null;
      _selectedHubName = null;
      _visibilityScope = ScheduleVisibilityScope.entireHub;
      _selectedApartmentIds.clear();
      _selectedApartmentNames.clear();
      _recurrenceEndDate = null;
      _recurrenceDaysOfWeek.clear();
      _selectedFarmerIds.clear();
      _selectedFarmerNames.clear();
      _selectedProducts.clear();
      _productPricing.clear();
      _priceControllers.forEach((_, controller) => controller.dispose());
      _priceControllers.clear();
      _profitControllers.forEach((_, controller) => controller.dispose());
      _profitControllers.clear();
      _deliverySlotType = ScheduleRecurrenceType.oneTime;
      _deliveryDate = null;
      _deliveryStartTime = const TimeOfDay(hour: 8, minute: 0);
      _deliveryEndTime = const TimeOfDay(hour: 18, minute: 0);
      _deliveryDaysOfWeek.clear();
      _deliveryCharges = 0.0;
      _cleaningCharges = 0.0;
      _deliveryChargesController.clear();
      _cleaningChargesController.clear();
      _currentStep = 0;
    });
  }

  void _updateProductPricing(String productId, double price, double profitMargin) {
    final index = _selectedProducts.indexWhere((p) => p.productId == productId);
    if (index >= 0) {
      setState(() {
        _selectedProducts[index] = _selectedProducts[index].copyWith(
          price: price,
          profitMargin: profitMargin,
        );
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Frame: centred dialog on tablet/desktop, full screen on phones.
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (context.isPhone) return _buildFullScreenFrame();

    final size = MediaQuery.sizeOf(context);
    final dialogWidth = math.min(1100.0, size.width - 48);
    final dialogHeight = math.min(size.height * 0.9, size.height - 48);
    final showSidePanel = dialogWidth >= 900;

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.surface,
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildDialogHeader(showSummaryButton: !showSidePanel),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: _buildStepper(),
            ),
            const Divider(height: 1),
            Expanded(
              child: _buildBody(
                showSidePanel: showSidePanel,
                padding: AppSpacing.xl,
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: _buildNavigationButtons(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullScreenFrame() {
    final theme = Theme.of(context);
    return Dialog.fullscreen(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          titleSpacing: 0,
          title: Text(
            'Create Operational Schedule',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
          actions: [
            IconButton(
              tooltip: 'Schedule summary',
              icon: const Icon(Icons.summarize_outlined),
              onPressed: _showSummarySheet,
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: _buildCompactStepper(),
            ),
            Expanded(
              child: _buildBody(showSidePanel: false, padding: AppSpacing.lg),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: _buildNavigationButtons(compact: true),
          ),
        ),
      ),
    );
  }

  Widget _buildDialogHeader({required bool showSummaryButton}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 12, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTone.primary.background,
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(
              Icons.event_note_outlined,
              color: AppTone.primary.foreground,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create Operational Schedule',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Set availability, location, products and delivery for a new schedule.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          if (showSummaryButton)
            IconButton(
              tooltip: 'Schedule summary',
              icon: const Icon(Icons.summarize_outlined, size: 20),
              onPressed: _showSummarySheet,
            ),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  /// Step body (scrolls) plus, on wide dialogs, the live summary panel.
  Widget _buildBody({required bool showSidePanel, required double padding}) {
    final stepView = SingleChildScrollView(
      key: ValueKey<int>(_currentStep),
      padding: EdgeInsets.all(padding),
      child: _buildStepContent(),
    );

    if (!showSidePanel) {
      return ColoredBox(color: AppColors.background, child: stepView);
    }

    return ColoredBox(
      color: AppColors.background,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: stepView),
          Container(
            width: 320,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(left: BorderSide(color: AppColors.border)),
            ),
            child: _buildSummaryPanel(),
          ),
        ],
      ),
    );
  }

  void _showSummarySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: _buildSummaryPanelContent(),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Stepper
  // ---------------------------------------------------------------------------

  Widget _buildStepper() {
    return LayoutBuilder(
      builder: (_, constraints) {
        if (constraints.maxWidth / _stepLabels.length < 104) {
          return _buildCompactStepper();
        }
        return _buildProgressIndicator();
      },
    );
  }

  Widget _buildProgressIndicator() {
    final theme = Theme.of(context);
    final count = _stepLabels.length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(count, (index) {
        final isCompleted = index < _currentStep;
        final isCurrent = index == _currentStep;
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: index == 0
                        ? const SizedBox()
                        : Container(
                            height: 2,
                            color: index <= _currentStep
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                  ),
                  _buildStepCircle(index),
                  Expanded(
                    child: index == count - 1
                        ? const SizedBox()
                        : Container(
                            height: 2,
                            color: isCompleted
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  _stepLabels[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                    color: isCurrent
                        ? AppColors.textPrimary
                        : isCompleted
                            ? AppColors.textSecondary
                            : AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildStepCircle(int index) {
    final isCompleted = index < _currentStep;
    final isCurrent = index == _currentStep;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isCompleted || isCurrent ? AppColors.primary : AppColors.surface,
        border: Border.all(
          color: isCurrent
              ? AppColors.primarySoft
              : isCompleted
                  ? AppColors.primary
                  : AppColors.borderStrong,
          width: isCurrent ? 4 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: isCompleted
          ? const Icon(Icons.check, color: Colors.white, size: 16)
          : Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isCurrent ? Colors.white : AppColors.textTertiary,
              ),
            ),
    );
  }

  Widget _buildCompactStepper() {
    final theme = Theme.of(context);
    final count = _stepLabels.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _stepLabels[_currentStep],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Step ${_currentStep + 1} of $count',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: (_currentStep + 1) / count,
            minHeight: 6,
            color: AppColors.primary,
            backgroundColor: AppColors.border,
          ),
        ),
      ],
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1DateAndTime();
      case 1:
        return _buildStep2Location();
      case 2:
        return _buildStep3Farmers();
      case 3:
        return _buildStep4Products();
      case 4:
        return _buildStep5DeliverySlot();
      case 5:
        return _buildStep6Charges();
      case 6:
        return _buildStep7Summary();
      default:
        return const SizedBox();
    }
  }

  // ---------------------------------------------------------------------------
  // Shared presentational helpers
  // ---------------------------------------------------------------------------

  Widget _buildStepHeader({required String title, required String subtitle}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildRequiredTag() {
    return Text(
      'Required',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.error,
            fontWeight: FontWeight.w600,
          ),
    );
  }

  Widget _buildInfoNote(
    String text, {
    AppTone tone = AppTone.info,
    IconData icon = Icons.info_outline,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: tone.background.withValues(alpha: 0.55),
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: tone.foreground.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tone.foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  /// A tappable field that opens a date/time picker.
  Widget _buildPickerTile({
    required IconData icon,
    required String label,
    required String? value,
    required String placeholder,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdAll,
        side: const BorderSide(color: AppColors.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.textTertiary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value ?? placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: value != null
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.expand_more, size: 20, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  /// Lays [children] out in equal-width columns derived from the available
  /// width (at least [minItemWidth] each, at most [maxColumns]).
  Widget _buildResponsiveGrid({
    required List<Widget> children,
    double minItemWidth = 220,
    int maxColumns = 4,
    double spacing = AppSpacing.md,
  }) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + spacing) / (minItemWidth + spacing))
            .floor()
            .clamp(1, maxColumns);
        final itemWidth =
            ((width - spacing * (columns - 1)) / columns).floorToDouble();
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }

  /// Bordered card that turns primary (and shows a check) when selected.
  Widget _buildSelectableCard({
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Material(
      color: selected ? AppColors.primarySubtle : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    );
  }

  Widget _buildCheckIndicator(bool selected) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.primary : AppColors.surface,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.borderStrong,
          width: 1.5,
        ),
      ),
      child: selected
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : null,
    );
  }

  // ---------------------------------------------------------------------------
  // Step 1: Date & Time
  // ---------------------------------------------------------------------------

  Widget _buildStep1DateAndTime() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Date & Time',
          subtitle:
              'Name the schedule and choose when its products are available to customers.',
        ),

        // Schedule Name
        AppSectionCard(
          title: 'Schedule Name',
          subtitle: 'This name will be displayed to customers',
          icon: Icons.label_outline,
          trailing: _buildRequiredTag(),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Enter a name for this schedule (e.g., Morning Delivery)',
              errorText: _scheduleName.isEmpty && _currentStep > 0
                  ? 'Schedule name is required'
                  : null,
            ),
            onChanged: (value) {
              setState(() {
                _scheduleName = value.trim();
              });
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Recurrence Selection
        AppSectionCard(
          title: 'Recurrence',
          subtitle: 'How often this schedule repeats',
          icon: Icons.repeat,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Recurrence Type Selection
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: Text(
                      _recurrenceType == ScheduleRecurrenceType.oneTime && _selectedDate != null
                          ? 'One Time: ${DateFormat('dd/MM/yyyy').format(_selectedDate!)}'
                          : 'One Time',
                    ),
                    selected: _recurrenceType == ScheduleRecurrenceType.oneTime,
                    onSelected: (selected) {
                      if (selected) {
                        _resetFormFields();
                        setState(() {
                          _recurrenceType = ScheduleRecurrenceType.oneTime;
                          // One-time schedule must have one-time delivery
                          _deliverySlotType = ScheduleRecurrenceType.oneTime;
                        });
                      }
                    },
                  ),
                  FilterChip(
                    label: const Text('Daily'),
                    selected: _recurrenceType == ScheduleRecurrenceType.daily,
                    onSelected: (selected) {
                      if (selected) {
                        _resetFormFields();
                        setState(() {
                          _recurrenceType = ScheduleRecurrenceType.daily;
                          // Daily schedule can have any delivery type, keep current if valid
                          if (_deliverySlotType != ScheduleRecurrenceType.oneTime &&
                              _deliverySlotType != ScheduleRecurrenceType.daily &&
                              _deliverySlotType != ScheduleRecurrenceType.weekly) {
                            _deliverySlotType = ScheduleRecurrenceType.oneTime;
                          }
                        });
                      }
                    },
                  ),
                  FilterChip(
                    label: const Text('Weekly'),
                    selected: _recurrenceType == ScheduleRecurrenceType.weekly,
                    onSelected: (selected) {
                      if (selected) {
                        _resetFormFields();
                        setState(() {
                          _recurrenceType = ScheduleRecurrenceType.weekly;
                          // Weekly schedule can only have one-time or weekly delivery
                          if (_deliverySlotType == ScheduleRecurrenceType.daily) {
                            _deliverySlotType = ScheduleRecurrenceType.oneTime;
                          }
                        });
                      }
                    },
                  ),
                ],
              ),

              // Daily Panel with Date Selection
              if (_recurrenceType == ScheduleRecurrenceType.daily) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildInfoNote(
                  'Daily Schedule: Products will be available every day from start date to end date during the specified time range (e.g., 10:00 AM - 6:00 PM daily)',
                  tone: AppTone.success,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppFormGrid(
                  minColumnWidth: 220,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    // Start Date
                    _buildPickerTile(
                      icon: Icons.event_outlined,
                      label: 'Start Date',
                      value: _selectedDate != null
                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                          : null,
                      placeholder: 'Select Start Date',
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _selectedDate = picked);
                        }
                      },
                    ),
                    // End Date
                    _buildPickerTile(
                      icon: Icons.event_outlined,
                      label: 'End Date',
                      value: _recurrenceEndDate != null
                          ? '${_recurrenceEndDate!.day}/${_recurrenceEndDate!.month}/${_recurrenceEndDate!.year}'
                          : null,
                      placeholder: 'Select End Date',
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _recurrenceEndDate ?? (_selectedDate ?? DateTime.now()),
                          firstDate: _selectedDate ?? DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _recurrenceEndDate = picked);
                        }
                      },
                    ),
                  ],
                ),
              ],

              // Weekly Panel with Date Selection
              if (_recurrenceType == ScheduleRecurrenceType.weekly) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildInfoNote(
                  'Weekly Schedule: Products will be available from start date + time to end date + time (e.g., Aug 2, 2026 10:00 AM to Aug 30, 2026 6:00 PM on selected days)',
                  tone: AppTone.warning,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppFormGrid(
                  minColumnWidth: 220,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    // Start Date
                    _buildPickerTile(
                      icon: Icons.event_outlined,
                      label: 'Start Date',
                      value: _selectedDate != null
                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                          : null,
                      placeholder: 'Select Start Date',
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() {
                            _selectedDate = picked;
                            if (_recurrenceDaysOfWeek.isEmpty) {
                              _recurrenceDaysOfWeek = [picked.weekday];
                            }
                          });
                        }
                      },
                    ),
                    // End Date
                    _buildPickerTile(
                      icon: Icons.event_outlined,
                      label: 'End Date',
                      value: _recurrenceEndDate != null
                          ? '${_recurrenceEndDate!.day}/${_recurrenceEndDate!.month}/${_recurrenceEndDate!.year}'
                          : null,
                      placeholder: 'Select End Date',
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _recurrenceEndDate ?? (_selectedDate ?? DateTime.now()),
                          firstDate: _selectedDate ?? DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _recurrenceEndDate = picked);
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Select Days', style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildDayChip(1, 'Mon'),
                    _buildDayChip(2, 'Tue'),
                    _buildDayChip(3, 'Wed'),
                    _buildDayChip(4, 'Thu'),
                    _buildDayChip(5, 'Fri'),
                    _buildDayChip(6, 'Sat'),
                    _buildDayChip(7, 'Sun'),
                  ],
                ),
              ],

              // Date Selection for One Time
              if (_recurrenceType == ScheduleRecurrenceType.oneTime) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildInfoNote(
                  'One-Time Schedule: Products will be available on the selected date during the specified time range (e.g., 10:00 AM - 6:00 PM on that day only)',
                ),
                const SizedBox(height: AppSpacing.lg),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: _buildPickerTile(
                      icon: Icons.event_outlined,
                      label: 'Date',
                      value: _selectedDate != null
                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                          : null,
                      placeholder: 'Select Date',
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _selectedDate = picked);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Full Day Toggle with Time Selection
        AppSectionCard(
          title: 'Time Range',
          subtitle: 'Hours during which products can be ordered',
          icon: Icons.schedule,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Full Day (24 Hours)', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          'Available around the clock on each schedule day',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Switch(
                    value: _isFullDay,
                    onChanged: (value) {
                      setState(() {
                        _isFullDay = value;
                        if (value) {
                          _startTime = const TimeOfDay(hour: 0, minute: 0);
                          _endTime = const TimeOfDay(hour: 23, minute: 59);
                        } else {
                          _startTime = null;
                          _endTime = null;
                        }
                      });
                    },
                  ),
                ],
              ),
              if (!_isFullDay) ...[
                const SizedBox(height: AppSpacing.lg),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  _recurrenceType == ScheduleRecurrenceType.oneTime
                      ? 'Products available during this time on selected date'
                      : _recurrenceType == ScheduleRecurrenceType.daily
                          ? 'Products available daily during this time range'
                          : 'Start time on start date to end time on end date',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                AppFormGrid(
                  minColumnWidth: 180,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    // Start Time
                    _buildPickerTile(
                      icon: Icons.access_time,
                      label: 'Start Time',
                      value: _startTime != null
                          ? '${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}'
                          : null,
                      placeholder: 'Start',
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _startTime ?? TimeOfDay.now(),
                        );
                        if (picked != null) {
                          setState(() => _startTime = picked);
                        }
                      },
                    ),
                    // End Time
                    _buildPickerTile(
                      icon: Icons.access_time,
                      label: 'End Time',
                      value: _endTime != null
                          ? '${_endTime!.hour.toString().padLeft(2, '0')}:${_endTime!.minute.toString().padLeft(2, '0')}'
                          : null,
                      placeholder: 'End',
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _endTime ?? TimeOfDay.now(),
                        );
                        if (picked != null) {
                          // Validate that end time is after start time
                          if (_startTime != null) {
                            final startMinutes = _startTime!.hour * 60 + _startTime!.minute;
                            final endMinutes = picked.hour * 60 + picked.minute;

                            if (endMinutes <= startMinutes) {
                              // Show error message
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('End time must be after start time'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                              return;
                            }
                          }
                          setState(() => _endTime = picked);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDayChip(int day, String label) {
    final isSelected = _recurrenceDaysOfWeek.contains(day);
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          if (selected) {
            _recurrenceDaysOfWeek.add(day);
          } else {
            _recurrenceDaysOfWeek.remove(day);
          }
        });
      },
    );
  }

  Widget _buildDeliveryDayChip(int day, String label) {
    final isSelected = _deliveryDaysOfWeek.contains(day);
    // For weekly schedule, only allow days that are in the schedule recurrence
    final isEnabled = (_recurrenceType != ScheduleRecurrenceType.weekly &&
                       _recurrenceType != ScheduleRecurrenceType.customDays) ||
                      _recurrenceDaysOfWeek.contains(day);

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: isEnabled ? (selected) {
        setState(() {
          if (selected) {
            _deliveryDaysOfWeek.add(day);
          } else {
            _deliveryDaysOfWeek.remove(day);
          }
        });
      } : null,
      backgroundColor: isEnabled ? null : AppColors.neutralSoft,
      disabledColor: AppColors.neutralSoft,
    );
  }

  // ---------------------------------------------------------------------------
  // Step 2: Location
  // ---------------------------------------------------------------------------

  Widget _buildStep2Location() {
    final branchesAsync = ref.watch(branchesStreamProvider);
    final hubsAsync = ref.watch(hubsStreamProvider);
    final apartmentsAsync = ref.watch(apartmentsStreamProvider);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Location',
          subtitle: 'Choose the branch and hub, and who can see this schedule.',
        ),

        AppSectionCard(
          title: 'Branch & Hub',
          icon: Icons.location_on_outlined,
          child: AppFormGrid(
            minColumnWidth: 220,
            children: [
              // Branch Selection
              branchesAsync.when(
                data: (branches) {
                  return DropdownButtonFormField<String>(
                    value: _selectedBranchId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Select Branch',
                    ),
                    items: branches
                        .map((branch) => DropdownMenuItem(
                              value: branch.id,
                              child: Text(
                                branch.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),)
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedBranchId = value;
                        _selectedBranchName = branches.firstWhere((b) => b.id == value).name;
                        _selectedHubId = null;
                        _selectedHubName = null;
                        _selectedApartmentIds.clear();
                        _selectedApartmentNames.clear();
                      });
                    },
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => Text(
                  'Error: $error',
                  style: const TextStyle(color: AppColors.error),
                ),
              ),

              // Hub Selection
              if (_selectedBranchId != null)
                hubsAsync.when(
                  data: (hubs) {
                    final filteredHubs = hubs
                        .where((hub) => hub.branchId == _selectedBranchId)
                        .toList();
                    return DropdownButtonFormField<String>(
                      value: _selectedHubId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Hub',
                      ),
                      items: filteredHubs
                          .map((hub) => DropdownMenuItem(
                                value: hub.id,
                                child: Text(
                                  hub.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),)
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedHubId = value;
                          _selectedHubName = filteredHubs.firstWhere((h) => h.id == value).name;
                          _selectedApartmentIds.clear();
                          _selectedApartmentNames.clear();
                        });
                      },
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) => Text(
                    'Error: $error',
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
            ],
          ),
        ),

        // Visibility Scope
        if (_selectedHubId != null) ...[
          const SizedBox(height: AppSpacing.lg),
          AppSectionCard(
            title: 'Visibility Scope',
            subtitle: 'Which customers can see this schedule',
            icon: Icons.visibility_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RadioListTile<ScheduleVisibilityScope>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Entire Hub'),
                  subtitle: const Text('All apartments in this hub'),
                  value: ScheduleVisibilityScope.entireHub,
                  groupValue: _visibilityScope,
                  onChanged: (value) {
                    setState(() {
                      _visibilityScope = value!;
                      _selectedApartmentIds.clear();
                      _selectedApartmentNames.clear();
                    });
                  },
                ),
                RadioListTile<ScheduleVisibilityScope>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Selected Apartments'),
                  subtitle: const Text('Choose specific apartments'),
                  value: ScheduleVisibilityScope.selectedApartments,
                  groupValue: _visibilityScope,
                  onChanged: (value) {
                    setState(() => _visibilityScope = value!);
                  },
                ),

                // Apartment Selection
                if (_visibilityScope == ScheduleVisibilityScope.selectedApartments)
                  apartmentsAsync.when(
                    data: (apartments) {
                      final filteredApartments = apartments
                          .where((apt) => apt.hubId == _selectedHubId)
                          .toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: AppSpacing.md),
                          const Divider(height: 1),
                          const SizedBox(height: AppSpacing.lg),
                          Text('Select Apartments', style: theme.textTheme.titleSmall),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: filteredApartments.map((apt) {
                              final isSelected = _selectedApartmentIds.contains(apt.id);
                              return FilterChip(
                                label: Text(apt.name),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _selectedApartmentIds.add(apt.id);
                                      _selectedApartmentNames.add(apt.name);
                                    } else {
                                      _selectedApartmentIds.remove(apt.id);
                                      _selectedApartmentNames.remove(apt.name);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.md),
                      child: LinearProgressIndicator(),
                    ),
                    error: (error, stack) => Text(
                      'Error: $error',
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 3: Farmers
  // ---------------------------------------------------------------------------

  Widget _buildStep3Farmers() {
    final farmersAsync = ref.watch(farmersStreamProvider);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Select Farmers',
          subtitle: 'Pick the farmers supplying products for this schedule.',
        ),
        farmersAsync.when(
          data: (farmers) {
            final activeFarmers = farmers
                .where((f) => f.isActive && !f.isDeleted)
                .toList();
            if (activeFarmers.isEmpty) {
              return const AppSurface(
                child: AppEmptyState(
                  title: 'No active farmers available',
                  icon: Icons.agriculture_outlined,
                  compact: true,
                ),
              );
            }

            final allSelected = activeFarmers.every((f) => _selectedFarmerIds.contains(f.id));

            void onToggleAll() {
              setState(() {
                if (allSelected) {
                  // Deselect all
                  _selectedFarmerIds.clear();
                  _selectedFarmerNames.clear();
                } else {
                  // Select all
                  _selectedFarmerIds.clear();
                  _selectedFarmerNames.clear();
                  for (var farmer in activeFarmers) {
                    _selectedFarmerIds.add(farmer.id);
                    _selectedFarmerNames.add(farmer.name);
                  }
                }
              });
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Select All / Deselect All button
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (allSelected)
                      OutlinedButton.icon(
                        onPressed: onToggleAll,
                        icon: const Icon(Icons.deselect, size: 18),
                        label: const Text('Deselect All'),
                      )
                    else
                      ElevatedButton.icon(
                        onPressed: onToggleAll,
                        icon: const Icon(Icons.select_all, size: 18),
                        label: const Text('Select All'),
                      ),
                    Text(
                      '${_selectedFarmerIds.length} of ${activeFarmers.length} selected',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Farmers grid
                _buildResponsiveGrid(
                  minItemWidth: 220,
                  maxColumns: 4,
                  children: activeFarmers.map((farmer) {
                    final isSelected = _selectedFarmerIds.contains(farmer.id);

                    void onSelected(bool selected) {
                      setState(() {
                        if (selected) {
                          _selectedFarmerIds.add(farmer.id);
                          _selectedFarmerNames.add(farmer.name);
                        } else {
                          _selectedFarmerIds.remove(farmer.id);
                          _selectedFarmerNames.remove(farmer.name);
                        }
                      });
                    }

                    return _buildSelectableCard(
                      selected: isSelected,
                      onTap: () => onSelected(!isSelected),
                      child: Row(
                        children: [
                          AppAvatar(
                            name: farmer.name,
                            size: 36,
                            tone: isSelected ? AppTone.primary : AppTone.neutral,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  farmer.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                if (farmer.location.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    farmer.location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          _buildCheckIndicator(isSelected),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            );
          },
          loading: () => const AppLoadingState(),
          error: (error, stack) => const AppSurface(
            child: AppErrorState(title: 'Error loading farmers'),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 4: Products
  // ---------------------------------------------------------------------------

  Widget _buildStep4Products() {
    final productsAsync = ref.watch(productsStreamProvider);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Select Products',
          subtitle:
              'Switch on the products to include and adjust their price and profit.',
        ),
        productsAsync.when(
          data: (products) {
            final activeProducts = products
                .where((p) => p.isActive && !p.isDeleted)
                .toList();
            final filteredProducts = _selectedFarmerIds.isEmpty
                ? activeProducts
                : activeProducts.where((p) => _selectedFarmerIds.contains(p.farmerId)).toList();
            filteredProducts.sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );

            if (filteredProducts.isEmpty) {
              return AppSurface(
                child: AppEmptyState(
                  title: _selectedFarmerIds.isEmpty
                      ? 'No products available'
                      : 'No products from selected farmers',
                  icon: Icons.inventory_2_outlined,
                  compact: true,
                ),
              );
            }

            // Group products by farmer
            final groupedProducts = <String, List<ProductModel>>{};
            for (final product in filteredProducts) {
              final farmerId = product.farmerId ?? 'unknown';
              if (!groupedProducts.containsKey(farmerId)) {
                groupedProducts[farmerId] = [];
              }
              groupedProducts[farmerId]!.add(product);
            }

            // Sort farmer cards A→Z by farmer name; unknown farmers last
            String? farmerNameFor(String farmerId) {
              final index = _selectedFarmerIds.indexOf(farmerId);
              return index >= 0 ? _selectedFarmerNames[index] : null;
            }

            final sortedGroups = groupedProducts.entries.toList()
              ..sort((a, b) {
                final nameA = farmerNameFor(a.key);
                final nameB = farmerNameFor(b.key);
                if (nameA == null && nameB == null) return 0;
                if (nameA == null) return 1;
                if (nameB == null) return -1;
                return nameA.toLowerCase().compareTo(nameB.toLowerCase());
              });

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: sortedGroups.map((entry) {
                final farmerId = entry.key;
                final farmerProducts = entry.value as List<ProductModel>;
                final farmerIndex = _selectedFarmerIds.indexOf(farmerId);
                final farmerName = farmerIndex >= 0 ? _selectedFarmerNames[farmerIndex] : 'Unknown Farmer';

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: AppSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Farmer header
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                          child: Row(
                            children: [
                              AppAvatar(name: farmerName, size: 36),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      farmerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${farmerProducts.length} products',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              // Select/Deselect All button for this farmer
                              Builder(
                                builder: (context) {
                                  final farmerProductIds = farmerProducts.map((p) => p.id).toSet();
                                  final selectedCount = _selectedProducts
                                      .where((sp) => farmerProductIds.contains(sp.productId))
                                      .length;
                                  final allSelected = selectedCount == farmerProducts.length;

                                  return TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        if (allSelected) {
                                          // Deselect all products from this farmer
                                          _selectedProducts.removeWhere(
                                            (sp) => farmerProductIds.contains(sp.productId),
                                          );
                                          for (var product in farmerProducts) {
                                            _productPricing.remove(product.id);
                                            _priceControllers.remove(product.id);
                                            _profitControllers.remove(product.id);
                                          }
                                        } else {
                                          // Select all products from this farmer
                                          for (var product in farmerProducts) {
                                            if (!_selectedProducts.any((sp) => sp.productId == product.id)) {
                                              _selectedProducts.add(ScheduleProductItem(
                                                productId: product.id,
                                                productName: product.name,
                                                productCategory: product.category,
                                                quantity: 1,
                                                price: product.price,
                                                profitMargin: product.profitMargin,
                                                farmerId: product.farmerId,
                                                farmerName: farmerName,
                                              ));
                                              _productPricing[product.id] = ProductPricing(
                                                price: product.price,
                                                profitMargin: product.profitMargin,
                                              );
                                              _priceControllers[product.id] = TextEditingController(
                                                text: product.price > 0 ? product.price.toStringAsFixed(0) : '',
                                              );
                                              _profitControllers[product.id] = TextEditingController(
                                                text: product.profitMargin > 0 ? product.profitMargin.toStringAsFixed(0) : '',
                                              );
                                            }
                                          }
                                        }
                                      });
                                    },
                                    icon: Icon(
                                      allSelected ? Icons.toggle_on : Icons.toggle_off,
                                      size: 24,
                                    ),
                                    label: Text(allSelected ? 'All ON' : 'All OFF'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: allSelected
                                          ? AppColors.primary
                                          : AppColors.textTertiary,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        // Products grid
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: _buildResponsiveGrid(
                            minItemWidth: 260,
                            maxColumns: 3,
                            children: farmerProducts.map((product) {
                              final existingItem = _selectedProducts
                                  .cast<ScheduleProductItem?>()
                                  .firstWhere(
                                    (p) => p?.productId == product.id,
                                    orElse: () => null,
                                  );
                              final isIncluded = existingItem != null;
                              final pricing = _productPricing[product.id] ??
                                  ProductPricing(
                                    price: product.price,
                                    profitMargin: product.profitMargin,
                                  );

                              void onIncludedChanged(bool value) {
                                setState(() {
                                  if (value) {
                                    _selectedProducts.add(ScheduleProductItem(
                                      productId: product.id,
                                      productName: product.name,
                                      productCategory: product.category,
                                      quantity: 1,
                                      price: product.price,
                                      profitMargin: product.profitMargin,
                                      farmerId: product.farmerId,
                                      farmerName: farmerName,
                                    ));
                                    _productPricing[product.id] = ProductPricing(
                                      price: product.price,
                                      profitMargin: product.profitMargin,
                                    );
                                    _priceControllers[product.id] = TextEditingController(
                                      text: product.price > 0
                                          ? product.price.toStringAsFixed(0)
                                          : '',
                                    );
                                    _profitControllers[product.id] = TextEditingController(
                                      text: product.profitMargin > 0
                                          ? product.profitMargin.toStringAsFixed(0)
                                          : '',
                                    );
                                  } else {
                                    _selectedProducts.removeWhere(
                                        (p) => p.productId == product.id);
                                    _productPricing.remove(product.id);
                                    _priceControllers.remove(product.id)?.dispose();
                                    _profitControllers.remove(product.id)?.dispose();
                                  }
                                });
                              }

                              return Material(
                                color: isIncluded ? AppColors.primarySubtle : AppColors.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.lgAll,
                                  side: BorderSide(
                                    color: isIncluded ? AppColors.primary : AppColors.border,
                                    width: isIncluded ? 1.5 : 1,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => onIncludedChanged(!isIncluded),
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: isIncluded
                                                    ? AppColors.primary
                                                    : AppColors.neutralSoft,
                                                borderRadius: AppRadius.smAll,
                                              ),
                                              child: Icon(
                                                isIncluded
                                                    ? Icons.check
                                                    : Icons.shopping_bag_outlined,
                                                color: isIncluded
                                                    ? Colors.white
                                                    : AppColors.textTertiary,
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: AppSpacing.md),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    product.name,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: theme.textTheme.bodyMedium?.copyWith(
                                                      fontWeight: FontWeight.w600,
                                                      color: isIncluded
                                                          ? AppColors.textPrimary
                                                          : AppColors.textSecondary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    product.category,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: theme.textTheme.bodySmall,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Switch(
                                              value: isIncluded,
                                              onChanged: onIncludedChanged,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (isIncluded)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            Text(
                                              'Base: ₹${product.price.toStringAsFixed(0)}/${product.unit}',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(height: AppSpacing.sm),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: TextField(
                                                    keyboardType: TextInputType.number,
                                                    decoration: const InputDecoration(
                                                      labelText: 'Price',
                                                      prefixText: '₹ ',
                                                      isDense: true,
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
                                                        _updateProductPricing(product.id, price, pricing.profitMargin);
                                                      });
                                                    },
                                                  ),
                                                ),
                                                const SizedBox(width: AppSpacing.sm),
                                                Expanded(
                                                  child: TextField(
                                                    keyboardType: TextInputType.number,
                                                    decoration: const InputDecoration(
                                                      labelText: 'Profit',
                                                      isDense: true,
                                                    ),
                                                    controller: _profitControllers.putIfAbsent(
                                                      product.id,
                                                      () => TextEditingController(
                                                        text: pricing.profitMargin > 0
                                                            ? pricing.profitMargin.toStringAsFixed(0)
                                                            : '',
                                                      ),
                                                    ),
                                                    onChanged: (value) {
                                                      final profit = double.tryParse(value) ?? 0;
                                                      setState(() {
                                                        _productPricing[product.id] =
                                                            ProductPricing(
                                                          price: pricing.price,
                                                          profitMargin: profit,
                                                        );
                                                        _updateProductPricing(product.id, pricing.price, profit);
                                                      });
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
          loading: () => const AppLoadingState(),
          error: (error, stack) => const AppSurface(
            child: AppErrorState(title: 'Error loading products'),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 5: Delivery slot
  // ---------------------------------------------------------------------------

  Widget _buildStep5DeliverySlot() {
    // Get allowed delivery slot types based on schedule recurrence
    final allowedDeliveryTypes = _getAllowedDeliverySlotTypes();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Delivery Slot',
          subtitle: 'Set when orders from this schedule are delivered.',
        ),

        // Info message based on schedule type
        _buildInfoNote(_getDeliverySlotInfoMessage()),
        const SizedBox(height: AppSpacing.lg),

        AppSectionCard(
          title: 'Delivery Type',
          subtitle: 'When should products be delivered?',
          icon: Icons.local_shipping_outlined,
          child: LayoutBuilder(
            builder: (_, constraints) {
              final showIcons = constraints.maxWidth >= 380;
              return Align(
                alignment: Alignment.centerLeft,
                // Delivery Slot Type Selection
                child: SegmentedButton<ScheduleRecurrenceType>(
                  segments: [
                    ButtonSegment(
                      value: ScheduleRecurrenceType.oneTime,
                      label: const Text('Once'),
                      icon: showIcons ? const Icon(Icons.event) : null,
                      enabled: allowedDeliveryTypes.contains(ScheduleRecurrenceType.oneTime),
                    ),
                    ButtonSegment(
                      value: ScheduleRecurrenceType.daily,
                      label: const Text('Daily'),
                      icon: showIcons ? const Icon(Icons.today) : null,
                      enabled: allowedDeliveryTypes.contains(ScheduleRecurrenceType.daily),
                    ),
                    ButtonSegment(
                      value: ScheduleRecurrenceType.weekly,
                      label: const Text('Weekly'),
                      icon: showIcons ? const Icon(Icons.calendar_view_week) : null,
                      enabled: allowedDeliveryTypes.contains(ScheduleRecurrenceType.weekly),
                    ),
                  ],
                  selected: {_deliverySlotType},
                  onSelectionChanged: (Set<ScheduleRecurrenceType> newSelection) {
                    setState(() {
                      _deliverySlotType = newSelection.first;
                      _deliveryDate = null;
                      _deliveryDaysOfWeek.clear();
                    });
                  },
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // One-Time Delivery
        if (_deliverySlotType == ScheduleRecurrenceType.oneTime)
          AppSectionCard(
            title: 'Select Delivery Date',
            icon: Icons.event_outlined,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: _buildPickerTile(
                  icon: Icons.calendar_today_outlined,
                  label: 'Delivery Date',
                  value: _deliveryDate != null
                      ? '${_deliveryDate!.day}/${_deliveryDate!.month}/${_deliveryDate!.year}'
                      : null,
                  placeholder: 'Select Delivery Date',
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _deliveryDate ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setState(() => _deliveryDate = picked);
                    }
                  },
                ),
              ),
            ),
          ),

        // Daily Delivery
        if (_deliverySlotType == ScheduleRecurrenceType.daily)
          AppSectionCard(
            title: 'Daily Delivery Time',
            icon: Icons.access_time,
            child: _buildDeliveryTimeFields(),
          ),

        // Weekly Delivery
        if (_deliverySlotType == ScheduleRecurrenceType.weekly)
          AppSectionCard(
            title: 'Select Delivery Days',
            icon: Icons.calendar_view_week,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Show warning if schedule is weekly
                if (_recurrenceType == ScheduleRecurrenceType.weekly ||
                    _recurrenceType == ScheduleRecurrenceType.customDays) ...[
                  _buildInfoNote(
                    'Only days selected in schedule are available',
                    tone: AppTone.warning,
                    icon: Icons.warning_amber,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildDeliveryDayChip(1, 'Mon'),
                    _buildDeliveryDayChip(2, 'Tue'),
                    _buildDeliveryDayChip(3, 'Wed'),
                    _buildDeliveryDayChip(4, 'Thu'),
                    _buildDeliveryDayChip(5, 'Fri'),
                    _buildDeliveryDayChip(6, 'Sat'),
                    _buildDeliveryDayChip(7, 'Sun'),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _buildDeliveryTimeFields(),
              ],
            ),
          ),
      ],
    );
  }

  /// Start/end delivery time pickers (shared by daily and weekly delivery).
  Widget _buildDeliveryTimeFields() {
    return AppFormGrid(
      minColumnWidth: 180,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        _buildPickerTile(
          icon: Icons.schedule,
          label: 'Start Time',
          value: _deliveryStartTime?.format(context),
          placeholder: 'Start Time',
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: _deliveryStartTime ?? const TimeOfDay(hour: 8, minute: 0),
            );
            if (picked != null) {
              setState(() => _deliveryStartTime = picked);
            }
          },
        ),
        _buildPickerTile(
          icon: Icons.schedule,
          label: 'End Time',
          value: _deliveryEndTime?.format(context),
          placeholder: 'End Time',
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: _deliveryEndTime ?? const TimeOfDay(hour: 18, minute: 0),
            );
            if (picked != null) {
              setState(() => _deliveryEndTime = picked);
            }
          },
        ),
      ],
    );
  }


  // Get allowed delivery slot types based on schedule recurrence
  List<ScheduleRecurrenceType> _getAllowedDeliverySlotTypes() {
    switch (_recurrenceType) {
      case ScheduleRecurrenceType.oneTime:
        // One-time schedule can only have one-time delivery
        return [ScheduleRecurrenceType.oneTime];
      case ScheduleRecurrenceType.daily:
        // Daily schedule can have any delivery type
        return [
          ScheduleRecurrenceType.oneTime,
          ScheduleRecurrenceType.daily,
          ScheduleRecurrenceType.weekly,
        ];
      case ScheduleRecurrenceType.weekly:
      case ScheduleRecurrenceType.customDays:
        // Weekly/custom schedule can have one-time or weekly delivery
        return [
          ScheduleRecurrenceType.oneTime,
          ScheduleRecurrenceType.weekly,
        ];
      default:
        return [ScheduleRecurrenceType.oneTime];
    }
  }

  // Get info message based on schedule type
  String _getDeliverySlotInfoMessage() {
    switch (_recurrenceType) {
      case ScheduleRecurrenceType.oneTime:
        return 'One-time schedules must have one-time delivery on the same date.';
      case ScheduleRecurrenceType.daily:
        return 'Daily schedules can have one-time, daily, or weekly delivery slots.';
      case ScheduleRecurrenceType.weekly:
      case ScheduleRecurrenceType.customDays:
        return 'Weekly schedules can have one-time or weekly delivery. Delivery days must match schedule days.';
      default:
        return 'Select when products should be delivered.';
    }
  }

  // Validate delivery days for weekly delivery
  bool _validateDeliveryDays() {
    // If not weekly delivery, no validation needed
    if (_deliverySlotType != ScheduleRecurrenceType.weekly) {
      return true;
    }

    // If schedule is weekly, delivery days must be subset of schedule days
    if (_recurrenceType == ScheduleRecurrenceType.weekly ||
        _recurrenceType == ScheduleRecurrenceType.customDays) {
      for (var deliveryDay in _deliveryDaysOfWeek) {
        if (!_recurrenceDaysOfWeek.contains(deliveryDay)) {
          return false;
        }
      }
    }

    return true;
  }

  // ---------------------------------------------------------------------------
  // Step 6: Charges
  // ---------------------------------------------------------------------------

  Widget _buildStep6Charges() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Charges',
          subtitle: 'Optional charges added on top of each order.',
        ),

        AppSectionCard(
          title: 'Additional Charges (Optional)',
          subtitle: 'These charges will be added to each order in this schedule',
          icon: Icons.receipt_long_outlined,
          child: AppFormGrid(
            minColumnWidth: 220,
            children: [
              // Delivery Charges
              TextField(
                controller: _deliveryChargesController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Delivery Charges',
                  hintText: 'Enter delivery charges (₹)',
                  prefixIcon: Icon(Icons.local_shipping_outlined, size: 20),
                ),
                onChanged: (value) {
                  setState(() {
                    _deliveryCharges = double.tryParse(value) ?? 0.0;
                  });
                },
              ),

              // Cleaning Charges
              TextField(
                controller: _cleaningChargesController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Cleaning Charges',
                  hintText: 'Enter cleaning charges (₹)',
                  prefixIcon: Icon(Icons.cleaning_services_outlined, size: 20),
                ),
                onChanged: (value) {
                  setState(() {
                    _cleaningCharges = double.tryParse(value) ?? 0.0;
                  });
                },
              ),
            ],
          ),
        ),

        // Summary Card
        if (_deliveryCharges > 0 || _cleaningCharges > 0) ...[
          const SizedBox(height: AppSpacing.lg),
          AppSectionCard(
            title: 'Charges Summary',
            icon: Icons.calculate_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_deliveryCharges > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text('Delivery Charges', style: theme.textTheme.bodyMedium),
                      ),
                      Text(
                        '₹${_deliveryCharges.toStringAsFixed(2)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                if (_cleaningCharges > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text('Cleaning Charges', style: theme.textTheme.bodyMedium),
                      ),
                      Text(
                        '₹${_cleaningCharges.toStringAsFixed(2)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Total Additional Charges',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      '₹${(_deliveryCharges + _cleaningCharges).toStringAsFixed(2)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Step 7: Review
  // ---------------------------------------------------------------------------

  Widget _buildStep7Summary() {
    final branchesAsync = ref.watch(branchesStreamProvider);
    final hubsAsync = ref.watch(hubsStreamProvider);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          title: 'Review & Create',
          subtitle: 'Check the details below, then create the schedule.',
        ),

        AppFormGrid(
          minColumnWidth: 300,
          children: [
            // Date & Time Section
            _buildSummarySection(
              icon: Icons.calendar_today_outlined,
              title: 'Date & Time',
              children: [
                _buildSummaryItem('Date',
                    _selectedDate != null ? DateFormat('dd/MM/yyyy').format(_selectedDate!) : 'Not selected',),
                _buildSummaryItem('Start Time',
                    _startTime != null ? '${_startTime!.hour}:${_startTime!.minute}' : 'Not selected',),
                _buildSummaryItem('End Time',
                    _endTime != null ? '${_endTime!.hour}:${_endTime!.minute}' : 'Not selected',),
              ],
            ),

            // Location Section
            _buildSummarySection(
              icon: Icons.location_on_outlined,
              title: 'Location',
              children: [
                branchesAsync.when(
                  data: (branches) {
                    final branch = branches.cast<BranchModel?>().firstWhere(
                      (b) => b?.id == _selectedBranchId,
                      orElse: () => null,
                    );
                    return _buildSummaryItem('Branch', branch?.name ?? 'Not selected');
                  },
                  loading: () => const SizedBox(),
                  error: (_, __) => const SizedBox(),
                ),
                hubsAsync.when(
                  data: (hubs) {
                    final hub = hubs.cast<HubModel?>().firstWhere(
                      (h) => h?.id == _selectedHubId,
                      orElse: () => null,
                    );
                    return _buildSummaryItem('Hub', hub?.name ?? 'Not selected');
                  },
                  loading: () => const SizedBox(),
                  error: (_, __) => const SizedBox(),
                ),
                _buildSummaryItem('Visibility', _visibilityScope.display),
                if (_visibilityScope == ScheduleVisibilityScope.selectedApartments)
                  _buildSummaryItem('Apartments',
                      _selectedApartmentNames.isEmpty ? 'None selected' : _selectedApartmentNames.join(', '),),
              ],
            ),

            // Farmers Section
            AppFormGridItem(
              fullWidth: true,
              child: _buildSummarySection(
                icon: Icons.agriculture_outlined,
                title: 'Farmers',
                children: [
                  _buildSummaryItem('Selected Farmers',
                      _selectedFarmerNames.isEmpty ? 'None selected' : _selectedFarmerNames.join(', '),),
                ],
              ),
            ),

            // Products Section
            AppFormGridItem(
              fullWidth: true,
              child: _buildSummarySection(
                icon: Icons.inventory_2_outlined,
                title: 'Products',
                children: [
                  if (_selectedProducts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text('No products selected', style: theme.textTheme.bodyMedium),
                    )
                  else
                    ...() {
                      // Group products by farmer
                      final groupedProducts = <String, List<ScheduleProductItem>>{};
                      for (final product in _selectedProducts) {
                        final farmerName = product.farmerName ?? 'Unknown Farmer';
                        if (!groupedProducts.containsKey(farmerName)) {
                          groupedProducts[farmerName] = [];
                        }
                        groupedProducts[farmerName]!.add(product);
                      }

                      return groupedProducts.entries.map((entry) {
                        final farmerName = entry.key;
                        final farmerProducts = entry.value;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: AppRadius.mdAll,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline,
                                    size: 18,
                                    color: AppColors.textTertiary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      farmerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  AppStatusBadge(
                                    label: '${farmerProducts.length}',
                                    dot: false,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ...farmerProducts.map((product) => Padding(
                                padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          text: product.productName,
                                          style: theme.textTheme.bodyMedium?.copyWith(
                                            color: AppColors.textPrimary,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: '  (${product.productCategory})',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '₹${product.price.toStringAsFixed(0)}',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),),
                            ],
                          ),
                        );
                      }).toList();
                    }(),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummarySection({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return AppSectionCard(
      title: title,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Live summary panel (side panel on wide dialogs, bottom sheet otherwise)
  // ---------------------------------------------------------------------------

  Widget _buildSummaryPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: _buildSummaryPanelContent(),
    );
  }

  Widget _buildPanelSection({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppColors.textTertiary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ...children,
      ],
    );
  }

  Widget _buildSummaryPanelContent() {
    final theme = Theme.of(context);
    const sectionGap = Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Divider(height: 1),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.summarize_outlined, size: 20, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Schedule Summary', style: theme.textTheme.titleMedium),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Date & Time
        _buildPanelSection(
          icon: Icons.calendar_today_outlined,
          title: 'Date & Time',
          children: [
            _buildSummaryItem('Date', _selectedDate != null
                ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                : 'Not selected',),
            if (_isFullDay)
              _buildSummaryItem('Duration', 'Full Day (24 Hours)')
            else ...[
              _buildSummaryItem('Start Time', _startTime != null
                  ? '${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}'
                  : 'Not selected',),
              _buildSummaryItem('End Time', _endTime != null
                  ? '${_endTime!.hour.toString().padLeft(2, '0')}:${_endTime!.minute.toString().padLeft(2, '0')}'
                  : 'Not selected',),
            ],
          ],
        ),

        sectionGap,

        // Location
        _buildPanelSection(
          icon: Icons.location_on_outlined,
          title: 'Location',
          children: [
            _buildSummaryItem('Branch', _selectedBranchName ?? 'Not selected'),
            _buildSummaryItem('Hub', _selectedHubName ?? 'Not selected'),
          ],
        ),

        sectionGap,

        // Visibility
        _buildPanelSection(
          icon: Icons.visibility_outlined,
          title: 'Visibility',
          children: [
            _buildSummaryItem('Scope', _visibilityScope == ScheduleVisibilityScope.entireHub
                ? 'Entire Hub'
                : 'Selected Apartments',),
            if (_visibilityScope == ScheduleVisibilityScope.selectedApartments)
              _buildSummaryItem('Apartments', _selectedApartmentNames.isEmpty
                  ? 'None selected'
                  : _selectedApartmentNames.join(', '),),
          ],
        ),

        sectionGap,

        // Recurrence
        _buildPanelSection(
          icon: Icons.repeat,
          title: 'Recurrence',
          children: [
            _buildSummaryItem('Type', _recurrenceType.name),
            if (_recurrenceType != ScheduleRecurrenceType.oneTime)
              _buildSummaryItem('End Date', _recurrenceEndDate != null
                  ? '${_recurrenceEndDate!.day}/${_recurrenceEndDate!.month}/${_recurrenceEndDate!.year}'
                  : 'Not set',),
            if (_recurrenceType == ScheduleRecurrenceType.customDays && _recurrenceDaysOfWeek.isNotEmpty)
              _buildSummaryItem('Days', _recurrenceDaysOfWeek.map((d) {
                final dayNames = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                return dayNames[d];
              }).join(', '),),
          ],
        ),

        sectionGap,

        // Farmers
        _buildPanelSection(
          icon: Icons.agriculture_outlined,
          title: 'Farmers',
          children: [
            _buildSummaryItem('Selected', _selectedFarmerNames.isEmpty
                ? 'None selected'
                : '${_selectedFarmerNames.length} farmers',),
            if (_selectedFarmerNames.isNotEmpty)
              ..._selectedFarmerNames.map((name) => Padding(
                padding: const EdgeInsets.only(left: 8, top: 4),
                child: Row(
                  children: [
                    const Icon(Icons.circle, size: 4, color: AppColors.textMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),),
          ],
        ),

        sectionGap,

        // Products
        _buildPanelSection(
          icon: Icons.inventory_2_outlined,
          title: 'Products',
          children: [
            _buildSummaryItem('Total', _selectedProducts.isEmpty
                ? 'None selected'
                : '${_selectedProducts.length} products',),
            if (_selectedProducts.isNotEmpty)
              ...() {
                final groupedProducts = <String, List<ScheduleProductItem>>{};
                for (final product in _selectedProducts) {
                  final farmerName = product.farmerName ?? 'Unknown Farmer';
                  if (!groupedProducts.containsKey(farmerName)) {
                    groupedProducts[farmerName] = [];
                  }
                  groupedProducts[farmerName]!.add(product);
                }

                return groupedProducts.entries.map((entry) {
                  final farmerName = entry.key;
                  final farmerProducts = entry.value;

                  return Padding(
                    padding: const EdgeInsets.only(left: 8, top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.person_outline, size: 14, color: AppColors.textTertiary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '$farmerName (${farmerProducts.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        ...farmerProducts.map((product) => Padding(
                          padding: const EdgeInsets.only(left: 20, top: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  product.productName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '₹${product.price.toStringAsFixed(0)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),),
                      ],
                    ),
                  );
                }).toList();
              }(),
          ],
        ),

        sectionGap,

        // Delivery Slot
        _buildPanelSection(
          icon: Icons.local_shipping_outlined,
          title: 'Delivery Slot',
          children: [
            _buildSummaryItem('Type', _deliverySlotType.name),
            if (_deliverySlotType == ScheduleRecurrenceType.oneTime)
              _buildSummaryItem('Delivery Date', _deliveryDate != null
                  ? '${_deliveryDate!.day}/${_deliveryDate!.month}/${_deliveryDate!.year}'
                  : 'Not selected',),
            if (_deliverySlotType == ScheduleRecurrenceType.daily) ...[
              _buildSummaryItem('Start Time', _deliveryStartTime != null
                  ? '${_deliveryStartTime!.hour.toString().padLeft(2, '0')}:${_deliveryStartTime!.minute.toString().padLeft(2, '0')}'
                  : 'Not selected',),
              _buildSummaryItem('End Time', _deliveryEndTime != null
                  ? '${_deliveryEndTime!.hour.toString().padLeft(2, '0')}:${_deliveryEndTime!.minute.toString().padLeft(2, '0')}'
                  : 'Not selected',),
            ],
            if (_deliverySlotType == ScheduleRecurrenceType.weekly) ...[
              _buildSummaryItem('Delivery Days', _deliveryDaysOfWeek.isEmpty
                  ? 'None selected'
                  : _deliveryDaysOfWeek.map((d) {
                      final dayNames = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                      return dayNames[d];
                    }).join(', '),),
              _buildSummaryItem('Start Time', _deliveryStartTime != null
                  ? '${_deliveryStartTime!.hour.toString().padLeft(2, '0')}:${_deliveryStartTime!.minute.toString().padLeft(2, '0')}'
                  : 'Not selected',),
              _buildSummaryItem('End Time', _deliveryEndTime != null
                  ? '${_deliveryEndTime!.hour.toString().padLeft(2, '0')}:${_deliveryEndTime!.minute.toString().padLeft(2, '0')}'
                  : 'Not selected',),
            ],
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Footer
  // ---------------------------------------------------------------------------

  Widget _buildNavigationButtons({bool compact = false}) {
    final backButton = OutlinedButton.icon(
      onPressed: () {
        setState(() => _currentStep--);
      },
      icon: const Icon(Icons.arrow_back, size: 18),
      label: const Text('Back'),
    );
    final nextButton = ElevatedButton(
      onPressed: _canProceed() ? () => setState(() => _currentStep++) : null,
      child: const Text('Next'),
    );
    final createButton = ElevatedButton(
      onPressed: (_canSubmit() && !_isCreatingSchedule) ? _submitSchedule : null,
      child: _isCreatingSchedule
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Text('Create Schedule'),
    );

    if (compact) {
      return Row(
        children: [
          if (_currentStep > 0) ...[
            Expanded(child: backButton),
            const SizedBox(width: AppSpacing.sm),
          ],
          if (_currentStep < 6) Expanded(child: nextButton),
          if (_currentStep == 6) Expanded(child: createButton),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            'Step ${_currentStep + 1} of ${_stepLabels.length}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textTertiary,
                ),
          ),
        ),
        if (_currentStep > 0) ...[
          backButton,
          const SizedBox(width: AppSpacing.sm),
        ],
        if (_currentStep < 6) nextButton,
        if (_currentStep == 6) createButton,
      ],
    );
  }

  bool _canProceed() {
    switch (_currentStep) {
      case 0: // Date & Time
        return _scheduleName.trim().isNotEmpty &&
            _selectedDate != null &&
            (_isFullDay || (_startTime != null && _endTime != null)) &&
            (_recurrenceType == ScheduleRecurrenceType.oneTime ||
                (_recurrenceType == ScheduleRecurrenceType.daily && _recurrenceEndDate != null) ||
                (_recurrenceType == ScheduleRecurrenceType.weekly && _recurrenceEndDate != null && _recurrenceDaysOfWeek.isNotEmpty));
      case 1: // Location
        return _selectedBranchId != null &&
            _selectedHubId != null &&
            (_visibilityScope == ScheduleVisibilityScope.entireHub ||
                _selectedApartmentIds.isNotEmpty);
      case 2: // Farmers
        return _selectedFarmerIds.isNotEmpty;
      case 3: // Products
        return _selectedProducts.isNotEmpty;
      case 4: // Delivery Slot
        final basicValidation = (_deliverySlotType == ScheduleRecurrenceType.oneTime && _deliveryDate != null) ||
            (_deliverySlotType == ScheduleRecurrenceType.daily && _deliveryStartTime != null && _deliveryEndTime != null) ||
            (_deliverySlotType == ScheduleRecurrenceType.weekly && _deliveryDaysOfWeek.isNotEmpty && _deliveryStartTime != null && _deliveryEndTime != null);
        // Also validate delivery days match schedule days
        return basicValidation && _validateDeliveryDays();
      case 5: // Charges
        return true; // Charges are optional
      case 6: // Summary
        return true;
      default:
        return false;
    }
  }

  bool _canSubmit() {
    return _canProceed();
  }

  void _submitSchedule() async {
    setState(() {
      _isCreatingSchedule = true;
    });

    try {
      final userAsync = ref.read(currentUserProvider);
      final user = userAsync.value;
      if (user == null) {
        setState(() {
          _isCreatingSchedule = false;
        });
        return;
      }

      final branchesAsync = ref.read(branchesStreamProvider);
      final hubsAsync = ref.read(hubsStreamProvider);

      final branches = branchesAsync.value ?? [];
      final hubs = hubsAsync.value ?? [];

      final branch = branches.cast<BranchModel?>().firstWhere(
        (b) => b?.id == _selectedBranchId,
        orElse: () => null,
      );
      final hub = hubs.cast<HubModel?>().firstWhere(
        (h) => h?.id == _selectedHubId,
        orElse: () => null,
      );

      final schedule = OperationalScheduleModel(
        id: '',
        scheduleName: _scheduleName,
        scheduledDate: _selectedDate!,
        startTime:
            '${_startTime!.hour.toString().padLeft(2, '0')}:${_startTime!.minute.toString().padLeft(2, '0')}',
        endTime:
            '${_endTime!.hour.toString().padLeft(2, '0')}:${_endTime!.minute.toString().padLeft(2, '0')}',
        branchId: _selectedBranchId!,
        branchName: branch?.name ?? '',
        hubId: _selectedHubId!,
        hubName: hub?.name ?? '',
        visibilityScope: _visibilityScope,
        selectedApartmentIds: _selectedApartmentIds,
        selectedApartmentNames: _selectedApartmentNames,
        products: _selectedProducts,
        isActive: true,
        isDeleted: false,
        createdAt: DateTime.now(),
        createdBy: user.id,
        recurrenceType: _recurrenceType,
        recurrenceEndDate: _recurrenceEndDate,
        recurrenceDaysOfWeek: _recurrenceDaysOfWeek,
        // Delivery slot fields
        deliverySlotType: _deliverySlotType,
        deliveryDate: _deliveryDate,
        deliveryStartTime: _deliveryStartTime != null
            ? '${_deliveryStartTime!.hour.toString().padLeft(2, '0')}:${_deliveryStartTime!.minute.toString().padLeft(2, '0')}'
            : null,
        deliveryEndTime: _deliveryEndTime != null
            ? '${_deliveryEndTime!.hour.toString().padLeft(2, '0')}:${_deliveryEndTime!.minute.toString().padLeft(2, '0')}'
            : null,
        deliveryDaysOfWeek: _deliveryDaysOfWeek,
        // Charges
        deliveryCharges: _deliveryCharges,
        cleaningCharges: _cleaningCharges,
      );

      final repository = ref.read(operationalScheduleRepositoryProvider);
      await repository.createSchedule(schedule, user.id, user.role);

      // Invalidate stats provider to trigger immediate update
      ref.invalidate(scheduleStatsProvider);

      if (mounted) {
        setState(() {
          _isCreatingSchedule = false;
        });
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Schedule created successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCreatingSchedule = false;
        });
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

extension on ScheduleVisibilityScope {
  String get display {
    switch (this) {
      case ScheduleVisibilityScope.entireHub:
        return 'Entire Hub';
      case ScheduleVisibilityScope.selectedApartments:
        return 'Selected Apartments';
    }
  }
}
