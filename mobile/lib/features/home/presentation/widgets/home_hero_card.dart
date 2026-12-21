import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../auth/domain/auth_session.dart';

/// Hero banner shared by both roles.
///
/// Clients get a greeting + "Find an Advocate" call to action; lawyers get a
/// "YOUR PRACTICE" eyebrow + "View Appointments".
class HomeHeroCard extends StatelessWidget {
  const HomeHeroCard({
    super.key,
    required this.session,
    required this.onPrimaryAction,
  });

  final AuthSession session;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final isLawyer = session.role.isLawyer;
    final firstName = _firstName(session.name);

    final titleStyle = context.text.headlineSmall?.copyWith(
      color: semantic.onHeroSurface,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: semantic.heroSurface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isLawyer) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: semantic.onHeroSurface.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                'YOUR PRACTICE',
                style: context.text.labelSmall?.copyWith(
                  color: semantic.accent,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Good to see you, '),
                TextSpan(
                  text: firstName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            style: titleStyle,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isLawyer
                ? 'Manage your practice, appointments, and client '
                    'conversations in one place.'
                : 'Find the right advocate or get preliminary information '
                    'about your legal concern.',
            style: context.text.bodyMedium?.copyWith(
              color: semantic.onHeroSurface.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: isLawyer ? 'View Appointments' : 'Find an Advocate',
            icon: isLawyer
                ? Icons.calendar_month_rounded
                : Icons.person_search_rounded,
            variant: AppButtonVariant.inverse,
            onPressed: onPrimaryAction,
          ),
        ],
      ),
    );
  }

  static String _firstName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }
}
