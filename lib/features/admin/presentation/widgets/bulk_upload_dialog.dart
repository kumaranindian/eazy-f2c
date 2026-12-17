import 'dart:convert';
import 'dart:typed_data';

import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/bulk_product_row.dart';
import 'package:f2c/features/admin/presentation/widgets/bulk_review_step.dart';
import 'package:f2c/features/admin/providers/bulk_product_import_provider.dart';
import 'package:f2c/features/admin/services/bulk_product_parser.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Multi-product upload: Upload -> Review & approve -> Import -> Result.
/// Full-screen on phones, a large dialog on tablet/desktop.
class BulkUploadDialog extends ConsumerWidget {
  const BulkUploadDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const BulkUploadDialog(),
    );
  }

  static const double _fullScreenBreakpoint = 720;

  static const _stepLabels = ['Upload', 'Review & approve', 'Import', 'Done'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bulkImportControllerProvider);
    final size = MediaQuery.sizeOf(context);
    final fullScreen = size.width < _fullScreenBreakpoint;
    final isImporting = state.step == BulkImportStep.importing;
    final current = state.step.index;

    return PopScope(
      canPop: !isImporting,
      child: AppDialog(
        title: 'Bulk Upload Products',
        subtitle: fullScreen
            ? 'Step ${current + 1} of ${_stepLabels.length} · '
                '${_stepLabels[current]}'
            : 'Add many products at once from an Excel or CSV sheet',
        icon: Icons.upload_file_outlined,
        maxWidth: 1360,
        scrollable: false,
        bodyPadding: EdgeInsets.zero,
        onClose: () {
          if (!isImporting) Navigator.of(context).pop();
        },
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!fullScreen) ...[
                _StepIndicator(labels: _stepLabels, current: current),
                const Divider(height: 1),
              ],
              Expanded(child: _body(state, fullScreen)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BulkImportState state, bool compact) {
    switch (state.step) {
      case BulkImportStep.upload:
        return _UploadStep(state: state);
      case BulkImportStep.review:
        return const BulkReviewStep();
      case BulkImportStep.importing:
        return _ImportingStep(state: state);
      case BulkImportStep.result:
        return _ResultStep(state: state);
    }
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.labels, required this.current});

  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceMuted,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            _StepDot(
              index: i,
              label: labels[i],
              done: i < current,
              active: i == current,
            ),
            if (i < labels.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: i < current ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.index,
    required this.label,
    required this.done,
    required this.active,
  });

  final int index;
  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final Color fill;
    final Color fg;
    if (done) {
      fill = AppColors.primary;
      fg = Colors.white;
    } else if (active) {
      fill = AppColors.primarySoft;
      fg = AppColors.primary;
    } else {
      fill = AppColors.surface;
      fg = AppColors.textTertiary;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(
              color: done || active ? AppColors.primary : AppColors.borderStrong,
            ),
          ),
          child: done
              ? const Icon(Icons.check, size: 15, color: Colors.white)
              : Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active || done
                ? AppColors.textPrimary
                : AppColors.textTertiary,
          ),
        ),
      ],
    );
  }
}

Future<void> _saveCsv(
  BuildContext context,
  String fileName,
  String content,
) async {
  try {
    await FilePicker.saveFile(
      dialogTitle: 'Save $fileName',
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save file: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

class _UploadStep extends ConsumerWidget {
  const _UploadStep({required this.state});

  final BulkImportState state;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(bulkImportControllerProvider.notifier);
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'csv'],
        withData: true,
      );
      final file = picked?.files.single;
      if (file == null) return;
      final bytes = file.bytes;
      if (bytes == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not read the selected file'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
      await controller.loadFile(bytes, file.name);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.xxl,
                  horizontal: AppSpacing.xl,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySubtle,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(color: AppColors.primarySoft, width: 1.5),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: AppColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.upload_file_outlined,
                        size: 28,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Upload a product sheet',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Excel (.xlsx) or CSV. You will review every row '
                      'before anything is saved.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    ElevatedButton.icon(
                      onPressed:
                          state.isLoading ? null : () => _pick(context, ref),
                      icon: state.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.folder_open_outlined, size: 18),
                      label: Text(
                        state.isLoading ? 'Reading file…' : 'Choose file',
                      ),
                    ),
                    if (state.fileName != null && state.isLoading)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          state.fileName!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              if (state.errors.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.errorSoft,
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 18,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final e in state.errors)
                              Text(
                                e,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AppColors.error,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const AppFormSectionLabel('Expected columns'),
              Text(
                'Sl No, PRODUCT NAME, DISPLAY NAME, PRICE, PROFIT MARGIN, '
                'STOCK, CATEGORY, UNIT, FARMER NAME',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const _Note(
                icon: Icons.person_outline,
                text: 'The farmer must already exist. Rows with an unknown '
                    'farmer cannot be imported.',
              ),
              const _Note(
                icon: Icons.image_not_supported_outlined,
                text: 'Products are created active without an image. Add '
                    'images later by editing the product.',
              ),
              const _Note(
                icon: Icons.sell_outlined,
                text: 'Price includes the profit margin, as in Add Product. '
                    'Schedule pricing is not affected.',
              ),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _saveCsv(
                    context,
                    'product_upload_template.csv',
                    BulkProductParser.templateCsv,
                  ),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Download template (.csv)'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.textTertiary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _ImportingStep extends StatelessWidget {
  const _ImportingStep({required this.state});

  final BulkImportState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = state.progressTotal;
    final value = total == 0 ? null : state.progressDone / total;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Importing products…',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xl),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  color: AppColors.primary,
                  backgroundColor: AppColors.neutralSoft,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '${state.progressDone} of $total',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Please keep this window open.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultStep extends ConsumerWidget {
  const _ResultStep({required this.state});

  final BulkImportState state;

  String _errorCsv(BulkImportResult result) {
    String q(String v) => '"${v.replaceAll('"', '""')}"';
    final buffer = StringBuffer('Row,Product,Reason\r\n');
    for (final f in result.failed) {
      buffer.write('${f.row.sheetRow},${q(f.row.name)},${q(f.message)}\r\n');
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = state.result;
    if (result == null) return const SizedBox.shrink();
    final controller = ref.read(bulkImportControllerProvider.notifier);
    final hasFailures = result.failed.isNotEmpty;
    final theme = Theme.of(context);
    final tone = hasFailures ? AppTone.warning : AppTone.success;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: tone.background,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasFailures
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline,
                    size: 32,
                    color: tone.foreground,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Text(
                  hasFailures
                      ? 'Import finished with errors'
                      : 'Import complete',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  _Stat('Created', result.created, Colors.green),
                  _Stat('Updated', result.updated, Colors.blue),
                  _Stat('Skipped', result.skipped, Colors.grey),
                  _Stat('Failed', result.failed.length, Colors.red),
                  _Stat(
                    'Categories added',
                    result.categoriesCreated,
                    Colors.teal,
                  ),
                  _Stat('Units added', result.unitsCreated, Colors.teal),
                ],
              ),
              if (hasFailures) ...[
                const SizedBox(height: AppSpacing.xl),
                const AppFormSectionLabel('Failed rows'),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < result.failed.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.error_outline,
                            color: AppColors.error,
                            size: 20,
                          ),
                          title: Text(
                            'Row ${result.failed[i].row.sheetRow} · '
                            '${result.failed[i].row.name}',
                            style: theme.textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            result.failed[i].message,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.lg,
          ),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (hasFailures)
                OutlinedButton.icon(
                  onPressed: () => _saveCsv(
                    context,
                    'bulk_upload_errors.csv',
                    _errorCsv(result),
                  ),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Download errors'),
                ),
              if (hasFailures)
                OutlinedButton.icon(
                  onPressed: controller.reviewFailed,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Review failed rows'),
                ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tone = AppTone.fromColor(color);
    return Container(
      width: 136,
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: tone.foreground,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
