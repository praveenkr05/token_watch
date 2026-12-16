import 'package:material_ui/material_ui.dart';

/// Smoothly animated linear progress bar for valid quota limits.
class UsageProgressIndicator extends StatelessWidget {
  final double percent; // 0.0 - 1.0
  final Color color;
  final double height;

  const UsageProgressIndicator({
    super.key,
    required this.percent,
    required this.color,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = percent.clamp(0.0, 1.0);
    final trackColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    return Semantics(
      value: '${(clamped * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: clamped),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return LinearProgressIndicator(
              value: value,
              minHeight: height,
              backgroundColor: trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            );
          },
        ),
      ),
    );
  }
}
