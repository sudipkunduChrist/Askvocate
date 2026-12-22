import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/auth/application/auth_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Draw behind transparent system bars on every Android version.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Create the container up front and kick off the secure-storage read before
  // the first frame so it runs in parallel with engine start-up.
  final container = ProviderContainer();
  container.read(authControllerProvider.notifier).preload();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const AskvocateApp(),
    ),
  );
}
