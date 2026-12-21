import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/coming_soon.dart';
import '../../../../core/widgets/app_logo_mark.dart';
import '../../../auth/domain/auth_session.dart';

/// Top bar of the Home screen: brand mark, screen context and notifications.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.session});

  final AuthSession session;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final isLawyer = session.role.isLawyer;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          const AppLogoMark(size: 38),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isLawyer ? 'Workspace' : 'Askvocate',
                  style: context.text.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  session.role.accountLabel,
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Tooltip(
            message: 'Notifications',
            child: Material(
              color: scheme.surface,
              shape: CircleBorder(side: BorderSide(color: scheme.outline)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () =>
                    showComingSoon(context, 'Notifications are coming soon.'),
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.notifications_none_rounded,
                    size: AppSizes.iconMd,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
