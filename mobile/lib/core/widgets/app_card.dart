import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Standard surface container: white card, 1px outline, 16px radius.
/// Uses the theme's CardTheme for colours and shape.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      color: backgroundColor,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, child: content),
    );
  }
}
