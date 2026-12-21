import 'package:material_ui/material_ui.dart';

/// Shows a friendly snackbar for a feature that arrives in a later phase.
void showComingSoon(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
