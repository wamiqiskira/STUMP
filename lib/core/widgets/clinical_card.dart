import 'package:material_ui/material_ui.dart';

import '../../shared/themes/app_theme.dart';

/// Calm bordered surface card used throughout P&O Clinical Studio.
class ClinicalCard extends StatelessWidget {
  const ClinicalCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color resolvedBorder = borderColor ?? theme.colorScheme.outline;
    final Color resolvedBg = backgroundColor ?? theme.colorScheme.surface;

    return Material(
      color: resolvedBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: resolvedBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child:
          onTap == null
              ? Padding(padding: padding, child: child)
              : InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
    );
  }
}
