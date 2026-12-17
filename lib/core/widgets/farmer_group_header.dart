import 'package:f2c/core/shared/utils/farmer_grouping.dart';
import 'package:f2c/core/theme/app_tokens.dart';
import 'package:flutter/material.dart';

/// Section heading shown above one farmer's items.
class FarmerGroupHeader extends StatelessWidget {
  const FarmerGroupHeader({required this.farmerName, super.key});

  final String farmerName;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: AppRadius.smAll,
            ),
            child: const Icon(
              Icons.agriculture_outlined,
              size: 15,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              farmerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Builds `[header, item, item, header, item, ...]` for [items] grouped by
/// farmer. [itemBuilder] receives the running 0-based position across all
/// groups (handy for serial numbers).
List<Widget> buildFarmerGroupedWidgets<T>(
  Iterable<T> items, {
  required String? Function(T item) farmerIdOf,
  required String? Function(T item) farmerNameOf,
  required Widget Function(T item, int position) itemBuilder,
}) {
  final widgets = <Widget>[];
  var position = 0;
  for (final group in groupByFarmer<T>(
    items,
    farmerIdOf: farmerIdOf,
    farmerNameOf: farmerNameOf,
  )) {
    widgets.add(FarmerGroupHeader(farmerName: group.farmerName));
    for (final item in group.items) {
      widgets.add(itemBuilder(item, position++));
    }
  }
  return widgets;
}
