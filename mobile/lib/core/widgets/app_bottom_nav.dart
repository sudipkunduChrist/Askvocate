import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _clientDestinations = [
  _NavDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  _NavDestination(
    label: 'Cases',
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment_rounded,
  ),
  _NavDestination(
    label: 'Messages',
    icon: Icons.chat_bubble_outline_rounded,
    selectedIcon: Icons.chat_bubble_rounded,
  ),
  _NavDestination(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

const _lawyerDestinations = [
  _NavDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  _NavDestination(
    label: 'Schedule',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
  ),
  _NavDestination(
    label: 'Messages',
    icon: Icons.chat_bubble_outline_rounded,
    selectedIcon: Icons.chat_bubble_rounded,
  ),
  _NavDestination(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

/// Signed-in bottom navigation. Mirrors the legacy tab bar:
/// Home | Cases (Schedule for lawyers) | Ask centre button (clients only) |
/// Messages | Profile.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.isLawyer,
    required this.onDestinationSelected,
    required this.onAsk,
  });

  /// Index of the active shell branch (0 = Home, 1 = Cases/Schedule,
  /// 2 = Messages, 3 = Profile).
  final int currentIndex;
  final bool isLawyer;
  final ValueChanged<int> onDestinationSelected;

  /// Opens the Legal Assistant. Only shown for client accounts.
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final destinations = isLawyer ? _lawyerDestinations : _clientDestinations;

    final children = <Widget>[];
    for (var i = 0; i < destinations.length; i++) {
      // The centre Ask button sits between Cases and Messages for clients.
      if (!isLawyer && i == 2) {
        children.add(Expanded(child: _AskButton(onTap: onAsk)));
      }
      children.add(
        Expanded(
          child: _NavItem(
            destination: destinations[i],
            selected: currentIndex == i,
            onTap: () => onDestinationSelected(i),
          ),
        ),
      );
    }

    return Material(
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outline)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(children: children),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? destination.selectedIcon : destination.icon,
              size: 24,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              destination.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AskButton extends StatelessWidget {
  const _AskButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Tooltip(
      message: 'Ask the Legal Assistant',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    semantic.actionGradientTop,
                    semantic.actionGradientBottom,
                  ],
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 22,
                color: context.colors.onPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Ask',
              style: context.text.labelSmall?.copyWith(
                color: context.colors.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
