import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_placeholder_screen.dart';
import '../../auth/application/auth_controller.dart';

/// "Cases" tab for clients and "Schedule" tab for lawyers. Appointments and
/// case tracking land here in a later phase.
class CasesScreen extends ConsumerWidget {
  const CasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLawyer =
        ref.watch(authControllerProvider).session?.role.isLawyer ?? false;

    return isLawyer
        ? const AppPlaceholderScreen(
            title: 'Schedule',
            icon: Icons.calendar_month_rounded,
            message: 'Your appointments and client schedule will appear here '
                'soon.',
          )
        : const AppPlaceholderScreen(
            title: 'Cases',
            icon: Icons.assignment_rounded,
            message: 'Your ongoing cases and upcoming appointments will appear '
                'here soon.',
          );
  }
}
