import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/coming_soon.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../data/lawyer_discovery_repository.dart';
import '../domain/lawyer_models.dart';

/// Full advocate profile loaded from `GET /lawyers/{record_id}` on the AI
/// service. Mirrors the legacy profile screen: hero header, rating/location
/// stats, about, dataset detail sections and Message / Book actions.
class LawyerProfileScreen extends ConsumerWidget {
  const LawyerProfileScreen({super.key, required this.lawyerId});

  final String lawyerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(lawyerProfileProvider(lawyerId));

    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.home);
      }
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: goBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Advocate Profile'),
      ),
      body: AppBackdrop(
        child: SafeArea(
          top: false,
          child: profileAsync.when(
            loading: () =>
                const AppLoader(message: 'Loading advocate profile…'),
            error: (error, _) => AppErrorState(
              title: 'Couldn’t load profile',
              message: error is ApiException
                  ? error.message
                  : 'Unable to load advocate details. Please try again.',
              onRetry: () => ref.invalidate(lawyerProfileProvider(lawyerId)),
            ),
            data: (profile) => _ProfileBody(profile: profile),
          ),
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.profile});

  final LawyerProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final sections = _sectionsFor(profile);

    // Build each block lazily while scrolling. Avoids constructing all detail
    // rows (and per-row selection machinery) up front, which kept the profile
    // scroll from staying smooth.
    final blocks = <WidgetBuilder>[
      (_) => _HeroHeader(profile: profile),
      (_) => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.star_rounded,
                    iconColor: context.semantic.accent,
                    value: profile.rating > 0
                        ? profile.rating.toStringAsFixed(1)
                        : '—',
                    label: 'Advocate rating',
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _StatCard(
                    icon: Icons.location_on_rounded,
                    iconColor: scheme.primary,
                    value: profile.city.isNotEmpty
                        ? profile.city
                        : (profile.state.isNotEmpty
                            ? profile.state
                            : '—'),
                    label: 'Location',
                  ),
                ),
              ],
            ),
          ),
      (_) => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('About', style: context.text.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  profile.bio,
                  style: context.text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
      for (final section in sections)
        (_) => Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xl),
              child: _DetailSectionCard(section: section),
            ),
    ];

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            key: const PageStorageKey('lawyer-profile'),
            addAutomaticKeepAlives: false,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xl,
            ),
            itemCount: blocks.length,
            itemBuilder: (context, index) => blocks[index](context),
          ),
        ),
        _ActionBar(),
      ],
    );
  }
}

class _DetailSectionCard extends StatelessWidget {
  const _DetailSectionCard({required this.section});

  final _DetailSection section;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          section.title,
          style: context.text.titleMedium?.copyWith(color: scheme.primary),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          child: Column(
            children: [
              for (var i = 0; i < section.rows.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.rows[i].label,
                        style: context.text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: double.infinity,
                        child: Text(
                          section.rows[i].value,
                          style: context.text.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.profile});

  final LawyerProfile profile;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final onHero = semantic.onHeroSurface;
    final subtitle = [
      profile.primaryPracticeArea,
      profile.experienceLevel.isNotEmpty
          ? profile.experienceLevel
          : (profile.yearsExperience > 0
              ? '${profile.yearsExperience} yrs experience'
              : ''),
    ].where((part) => part.isNotEmpty).join(' • ');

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
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: onHero.withValues(alpha: 0.16),
                ),
                child: Text(
                  profile.initials,
                  style: context.text.titleLarge?.copyWith(color: onHero),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleLarge?.copyWith(color: onHero),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        style: context.text.bodySmall?.copyWith(
                          color: onHero.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (profile.isVerified) ...[
            const SizedBox(height: AppSpacing.md),
            AppStatusBadge(
              label: profile.verificationStatus,
              kind: AppStatusKind.success,
              icon: Icons.verified_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          Icon(icon, size: 24, color: iconColor),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: AppButton(
              label: 'Message',
              variant: AppButtonVariant.outline,
              size: AppButtonSize.small,
              onPressed: () => showComingSoon(
                context,
                'Messaging will be available when this advocate registers '
                'on Askvocate.',
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppButton(
              label: 'Book Appointment',
              size: AppButtonSize.small,
              onPressed: () => showComingSoon(
                context,
                'Booking will be available when this advocate registers '
                'on Askvocate.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;
}

class _DetailSection {
  const _DetailSection(this.title, this.rows);

  final String title;
  final List<_DetailRow> rows;
}

String _readable(String value) => value
    .replaceAll(';', ' • ')
    .replaceAll('  ', ' ')
    .trim();

String _formatFee(int amount) {
  final digits = amount.toString();
  if (digits.length <= 3) return '₹$digits';
  final lastThree = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '₹${groups.join(',')},$lastThree';
}

List<_DetailSection> _sectionsFor(LawyerProfile p) {
  List<_DetailRow> build(
    List<(String, String)> raw,
  ) {
    return [
      for (final (label, value) in raw)
        if (value.trim().isNotEmpty && value.trim().toLowerCase() != 'nan')
          _DetailRow(label, value.trim()),
    ];
  }

  final sections = <_DetailSection>[];

  void add(String title, List<(String, String)> raw) {
    final rows = build(raw);
    if (rows.isNotEmpty) sections.add(_DetailSection(title, rows));
  }

  add('Practice', [
    ('Advocate ID', p.recordId),
    ('Designation', p.designation),
    ('Primary practice area', p.primaryPracticeArea),
    ('Other practice areas', _readable(p.secondaryPracticeAreas)),
    ('Practice type', p.practiceType),
    ('Experience', p.experienceLevel),
    (
      'Years of experience',
      p.yearsExperience > 0 ? '${p.yearsExperience}' : '',
    ),
    ('Cases handled', p.casesHandled > 0 ? '${p.casesHandled}' : ''),
    ('Firm / organisation', p.firm),
  ]);

  add('Enrollment & education', [
    ('Verification', p.verificationStatus),
    ('Advocate status', p.advocateStatus),
    ('Bar council', p.barCouncil),
    ('Enrollment number', p.enrollmentNumber),
    ('Enrollment date', p.enrollmentDate),
    ('Bar membership', p.barMembership),
    ('Law degree', p.lawDegree),
    ('Law school', p.lawSchool),
  ]);

  add('Courts & location', [
    ('Primary court', p.primaryCourt),
    ('Other courts', _readable(p.otherCourts)),
    ('Office address', p.officeAddress),
    ('City', p.city),
    ('District', p.district),
    ('State', p.state),
    ('PIN code', p.pincode),
  ]);

  add('Consultation & contact', [
    ('Languages', _readable(p.languages)),
    ('Consultation mode', _readable(p.consultationMode)),
    ('Availability', p.availability),
    (
      'Consultation fee',
      p.consultationFee > 0 ? _formatFee(p.consultationFee) : '',
    ),
    ('Email', p.email),
    ('Phone', p.phone),
    ('Gender', p.gender),
  ]);

  return sections;
}
