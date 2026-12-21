import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import 'guide_section.dart';

class ColorSection extends StatelessWidget {
  const ColorSection({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    final swatches = <(String, Color)>[
      ('Primary · Indigo', scheme.primary),
      ('On Primary', scheme.onPrimary),
      ('Primary Container · Selected', scheme.primaryContainer),
      ('Secondary · Lavender', scheme.secondary),
      ('On Secondary', scheme.onSecondary),
      ('Secondary Container', scheme.secondaryContainer),
      ('Accent · Amber', semantic.accent),
      ('Accent Container', semantic.accentContainer),
      ('Surface', scheme.surface),
      ('Surface Container Low', scheme.surfaceContainerLow),
      ('Outline', scheme.outline),
      ('Error', scheme.error),
      ('Success', semantic.success),
      ('Success Container', semantic.successContainer),
      ('Warning', semantic.warning),
      ('Info', semantic.info),
    ];

    return GuideSection(
      title: 'Colour',
      subtitle: 'Light theme is Lavender + Indigo (#F5F2FF canvas, #FFFFFF '
          'cards, #6554D9 primary); dark theme is Navy + Blue (#0B1220 '
          'canvas, #17243A cards, #4169F5 primary). Primary actions use the '
          'primary colour with white labels; amber stays a highlight accent. '
          'Toggle light/dark at the top.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tileWidth = (constraints.maxWidth - AppSpacing.md) / 2;
          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              for (final (name, color) in swatches)
                SizedBox(
                  width: tileWidth,
                  child: SwatchTile(name: name, color: color),
                ),
            ],
          );
        },
      ),
    );
  }
}
