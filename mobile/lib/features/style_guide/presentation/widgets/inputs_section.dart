import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'guide_section.dart';

class InputsSection extends StatelessWidget {
  const InputsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return const GuideSection(
      title: 'Text fields',
      subtitle: 'Rounded 12px, outlined, filled surface. Password fields get a '
          'built-in visibility toggle.',
      child: Column(
        children: [
          AppTextField(
            label: 'Email address',
            hint: 'you@example.com',
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
          ),
          SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'Password',
            hint: 'Enter your password',
            obscureText: true,
            textInputAction: TextInputAction.done,
          ),
          SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'PAN number',
            hint: 'ABCDE1234F',
            helperText: '10-character PAN as printed on your card',
            errorText: 'Enter a valid PAN number',
          ),
          SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'Disabled field',
            hint: 'Not editable',
            enabled: false,
          ),
        ],
      ),
    );
  }
}
