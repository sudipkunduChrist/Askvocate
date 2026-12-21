import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Rounded search pill used at the top of the client Home feed.
class HomeSearchBar extends StatefulWidget {
  const HomeSearchBar({
    super.key,
    required this.onSubmitted,
    required this.onFilterTap,
  });

  final ValueChanged<String> onSubmitted;
  final VoidCallback onFilterTap;

  @override
  State<HomeSearchBar> createState() => _HomeSearchBarState();
}

class _HomeSearchBarState extends State<HomeSearchBar> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;

    return Container(
      height: 54,
      padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: widget.onSubmitted,
              style: context.text.bodyMedium?.copyWith(color: scheme.onSurface),
              decoration: InputDecoration(
                hintText: 'Search advocates, legal areas, or services...',
                hintMaxLines: 1,
                hintStyle: context.text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Filter options',
            onPressed: widget.onFilterTap,
            icon: Icon(
              Icons.tune_rounded,
              size: 20,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
