import 'package:material_ui/material_ui.dart';

/// Compact Askvocate brand tile (gold scales on cream/navy) used in headers
/// and placeholders. Full-size branding on the splash uses the round emblem.
class AppLogoMark extends StatelessWidget {
  const AppLogoMark({super.key, this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/app_icon_tile.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Askvocate logo',
    );
  }
}
