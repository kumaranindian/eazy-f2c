import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/utils/schedule_filter.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:flutter/material.dart';

/// Schedule name dropdown for the admin order-based pages. Options come from
/// the schedule names present on [orders], so it only offers schedules that
/// can actually match. Rendered as a compact outlined dropdown that matches
/// the other toolbar filters (44px tall, 1px border, white fill).
class ScheduleNameFilter extends StatelessWidget {
  const ScheduleNameFilter({
    super.key,
    required this.orders,
    required this.selected,
    required this.onChanged,
  });

  final List<OrderModel> orders;

  /// `null` for all schedules, [kNoScheduleFilterValue] for orders without a
  /// schedule, otherwise a schedule name.
  final String? selected;
  final ValueChanged<String?> onChanged;

  static const String _allLabel = 'All Schedules';
  static const String _noneLabel = 'No schedule';
  static const double _maxLabelWidth = 200;

  @override
  Widget build(BuildContext context) {
    final names = ScheduleFilter.namesOf(orders);
    final hasUnscheduled = ScheduleFilter.hasUnscheduled(orders);

    // Keep the current selection selectable even if the data no longer has
    // it (e.g. a date range change), so the dropdown never shows a value the
    // list is still filtering on without an entry for it.
    final options = <String?>[
      null,
      ...names,
      if (hasUnscheduled || selected == kNoScheduleFilterValue)
        kNoScheduleFilterValue,
      if (selected != null &&
          selected != kNoScheduleFilterValue &&
          !names.contains(selected))
        selected,
    ];

    String labelOf(String? value) {
      if (value == null) return _allLabel;
      if (value == kNoScheduleFilterValue) return _noneLabel;
      return value;
    }

    Widget label(String? value) => ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxLabelWidth),
          child: Text(
            labelOf(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5),
          ),
        );

    final isFiltered = selected != null;

    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 12, right: 8),
      decoration: BoxDecoration(
        color: isFiltered ? AppColors.primarySubtle : AppColors.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(
          color: isFiltered ? AppColors.primary : AppColors.borderStrong,
        ),
      ),
      child: Center(
        widthFactor: 1,
        child: DropdownButton<String?>(
          value: selected,
          underline: const SizedBox(),
          isDense: true,
          borderRadius: AppRadius.mdAll,
          dropdownColor: AppColors.surface,
          icon: const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: AppColors.textTertiary,
            ),
          ),
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          items: [
            for (final option in options)
              DropdownMenuItem<String?>(value: option, child: label(option)),
          ],
          selectedItemBuilder: (context) => [
            for (final option in options)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.event_note_outlined,
                    size: 18,
                    color: isFiltered
                        ? AppColors.primary
                        : AppColors.textTertiary,
                  ),
                  const SizedBox(width: 8),
                  label(option),
                ],
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}
