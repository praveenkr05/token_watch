import 'package:material_ui/material_ui.dart';

/// Theme-adaptive Token Watch logo (transparent background):
/// - Light theme: black + orange ring
/// - Dark theme: white + orange ring
class TokenWatchLogo extends StatelessWidget {
  final double size;

  const TokenWatchLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      isDark
          ? 'assets/images/token_watch_logo_dark.png'
          : 'assets/images/token_watch_logo_light.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}
