import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import 'guide_section.dart';

class TypographySection extends StatelessWidget {
  const TypographySection({super.key});

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final subtle = context.colors.onSurfaceVariant;

    final rows = <(String, TextStyle?, String)>[
      ('Display Large', text.displayLarge, 'Justice, guided.'),
      ('Display Small', text.displaySmall, 'Welcome to Askvocate'),
      ('Headline Medium', text.headlineMedium, 'Find the right advocate'),
      ('Headline Small', text.headlineSmall, 'My Documents'),
      ('Title Large', text.titleLarge, 'Adv. Anjali Sharma'),
      ('Title Medium', text.titleMedium, 'Corporate Law · 10 yrs'),
      ('Body Large', text.bodyLarge, 'Describe your legal issue in your own words and we will match you with verified advocates.'),
      ('Body Medium', text.bodyMedium, 'Your Aadhaar and PAN details stay encrypted in transit and are never logged.'),
      ('Body Small', text.bodySmall, 'Updated 2 minutes ago'),
      ('Label Large', text.labelLarge, 'Continue'),
      ('Label Small', text.labelSmall, 'VERIFIED'),
    ];

    return GuideSection(
      title: 'Typography',
      subtitle: 'One family — Plus Jakarta Sans — across every screen.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.lg),
            _StyleRow(
              name: rows[i].$1,
              style: rows[i].$2,
              sample: rows[i].$3,
              subtleColor: subtle,
            ),
          ],
        ],
      ),
    );
  }
}

class _StyleRow extends StatelessWidget {
  const _StyleRow({
    required this.name,
    required this.style,
    required this.sample,
    required this.subtleColor,
  });

  final String name;
  final TextStyle? style;
  final String sample;
  final Color subtleColor;

  @override
  Widget build(BuildContext context) {
    final size = style?.fontSize?.toStringAsFixed(0) ?? '—';
    final weight = style?.fontWeight?.value ?? 400;
    final spec = '$name  ·  $size / $weight';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          spec,
          style: context.text.labelSmall?.copyWith(color: subtleColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(sample, style: style),
      ],
    );
  }
}
