import 'package:material_ui/material_ui.dart';

/// Soft mist atmospheric backdrop with subtle mint-emerald ambient glow
/// behind Liquid Glass cards.
class AppBackdrop extends StatelessWidget {
  final Widget child;

  const AppBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [
                        Color(0xFF0B100F),
                        Color(0xFF0E1513),
                        Color(0xFF0B100F),
                      ]
                    : const [
                        Color(0xFFF6F8F7),
                        Color(0xFFF2F5F3),
                        Color(0xFFEDF2F0),
                      ],
              ),
            ),
          ),
        ),
        Positioned(
          top: -100,
          right: -60,
          child: IgnorePointer(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    cs.primary.withValues(alpha: isDark ? 0.14 : 0.10),
                    cs.primary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
