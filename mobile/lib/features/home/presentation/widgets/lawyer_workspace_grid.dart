import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// 2×2 "Your workspace" grid on the lawyer Home feed.
class LawyerWorkspaceGrid extends StatelessWidget {
  const LawyerWorkspaceGrid({
    super.key,
    required this.onAppointments,
    required this.onMessages,
    required this.onProfile,
    required this.onInsights,
  });

  final VoidCallback onAppointments;
  final VoidCallback onMessages;
  final VoidCallback onProfile;
  final VoidCallback onInsights;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _WorkspaceCard(
                icon: Icons.calendar_month_rounded,
                title: 'Appointments',
                subtitle: 'View your schedule',
                background: scheme.primaryContainer,
                foreground: scheme.onPrimaryContainer,
                onTap: onAppointments,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _WorkspaceCard(
                icon: Icons.chat_bubble_rounded,
                title: 'Messages',
                subtitle: 'Client conversations',
                background: semantic.successContainer,
                foreground: semantic.onSuccessContainer,
                onTap: onMessages,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _WorkspaceCard(
                icon: Icons.person_rounded,
                title: 'My profile',
                subtitle: 'Manage your details',
                background: semantic.accentContainer,
                foreground: semantic.onAccentContainer,
                onTap: onProfile,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _WorkspaceCard(
                icon: Icons.description_rounded,
                title: 'Legal insights',
                subtitle: 'Browse useful reads',
                background: semantic.infoContainer,
                foreground: semantic.onInfoContainer,
                onTap: onInsights,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;

    return SizedBox(
      height: 136,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(color: scheme.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, size: 22, color: foreground),
                ),
                const Spacer(),
                Text(title, style: context.text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
