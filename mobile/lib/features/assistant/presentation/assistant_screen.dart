import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_placeholder_screen.dart';

/// Full-screen Legal Assistant destination opened from the centre "Ask"
/// button and the home promo card. The chat experience arrives in a later
/// phase.
class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPlaceholderScreen(
      title: 'Legal Assistant',
      icon: Icons.auto_awesome_rounded,
      message: 'Ask a legal question and get plain-language guidance. The '
          'assistant will be available here soon.',
      showBack: true,
    );
  }
}
