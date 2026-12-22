import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_placeholder_screen.dart';

/// Messages tab placeholder — client and lawyer conversations arrive in a
/// later phase.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPlaceholderScreen(
      title: 'Messages',
      icon: Icons.chat_bubble_outline_rounded,
      message: 'Your conversations with advocates and clients will appear '
          'here soon.',
    );
  }
}
