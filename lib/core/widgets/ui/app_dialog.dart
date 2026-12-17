import 'package:flutter/material.dart';

import 'package:f2c/core/theme/app_tokens.dart';
import 'package:f2c/core/widgets/responsive_breakpoints.dart';

/// Standard frame for every form/detail dialog.
///
///  * Wider than a phone: a centred dialog, at most [maxWidth] wide and 90%
///    of the screen tall, with a header (icon, title, close), a scrolling
///    body and a footer of [actions] aligned right.
///  * Phone (< 600): a full-screen dialog with an app bar and the actions
///    pinned to the bottom, so long forms are usable with the keyboard up.
///
/// Return it from `showDialog(builder: ...)`. Closing via the X pops with
/// `null`, the same as tapping the barrier.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
    this.iconTone = AppTone.primary,
    this.actions = const [],
    this.maxWidth = 560,
    this.scrollable = true,
    this.onClose,
    this.bodyPadding,
    this.showCloseButton = true,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final AppTone iconTone;
  final Widget child;
  final List<Widget> actions;
  final double maxWidth;

  /// Set false when [child] manages its own scrolling (e.g. contains an
  /// Expanded list); it then receives bounded height.
  final bool scrollable;
  final VoidCallback? onClose;
  final EdgeInsets? bodyPadding;
  final bool showCloseButton;

  void _close(BuildContext context) {
    if (onClose != null) {
      onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = context.isPhone;
    return isPhone ? _buildFullScreen(context) : _buildDialog(context);
  }

  Widget _body(BuildContext context, EdgeInsets padding) {
    final inner = Padding(padding: bodyPadding ?? padding, child: child);
    return scrollable ? SingleChildScrollView(child: inner) : inner;
  }

  Widget _buildDialog(BuildContext context) {
    final theme = Theme.of(context);
    final height = MediaQuery.sizeOf(context).height;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconTone.background,
                        borderRadius: AppRadius.mdAll,
                      ),
                      child: Icon(icon, color: iconTone.foreground, size: 22),
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleLarge),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(subtitle!, style: theme.textTheme.bodyMedium),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (showCloseButton)
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => _close(context),
                    ),
                ],
              ),
            ),
            const Divider(),
            Flexible(child: _body(context, const EdgeInsets.all(24))),
            if (actions.isNotEmpty) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: actions,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFullScreen(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: showCloseButton
              ? IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => _close(context),
                )
              : null,
          titleSpacing: showCloseButton ? 0 : 16,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
        body: _body(context, const EdgeInsets.all(16)),
        bottomNavigationBar: actions.isEmpty
            ? null
            : SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.sm),
                        Expanded(child: actions[i]),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// Lays form fields out in a responsive grid: 1 column on phones, [columns]
/// columns when there is room. Wrap a child in [AppFormGridItem] with
/// `fullWidth: true` to make it span the whole row.
class AppFormGrid extends StatelessWidget {
  const AppFormGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = AppSpacing.lg,
    this.runSpacing = AppSpacing.lg,
    this.minColumnWidth = 240,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;
  final double runSpacing;
  final double minColumnWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        var cols = columns;
        while (cols > 1 && (width - spacing * (cols - 1)) / cols < minColumnWidth) {
          cols--;
        }
        final cellWidth = (width - spacing * (cols - 1)) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: [
            for (final child in children)
              SizedBox(
                width: (child is AppFormGridItem && child.fullWidth) ? width : cellWidth,
                child: child,
              ),
          ],
        );
      },
    );
  }
}

class AppFormGridItem extends StatelessWidget {
  const AppFormGridItem({super.key, required this.child, this.fullWidth = false});

  final Widget child;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) => child;
}

/// Small uppercase label used to group fields inside a form.
class AppFormSectionLabel extends StatelessWidget {
  const AppFormSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppColors.textTertiary,
        ),
      ),
    );
  }
}
