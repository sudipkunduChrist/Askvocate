import 'package:material_ui/material_ui.dart';

import 'app_backdrop.dart';
import 'app_empty_state.dart';

/// Full-screen placeholder for destinations that arrive in a later phase.
class AppPlaceholderScreen extends StatelessWidget {
  const AppPlaceholderScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.message,
    this.showBack = false,
  });

  final String title;
  final IconData icon;
  final String message;

  /// Shows an app bar with a back button for pushed (non-tab) screens.
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showBack ? AppBar(title: Text(title)) : null,
      body: AppBackdrop(
        child: SafeArea(
          bottom: false,
          child: AppEmptyState(
            icon: icon,
            title: title,
            message: message,
          ),
        ),
      ),
    );
  }
}
