import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_spacing.dart';

/// Liquid Glass container with backdrop blur, translucent frosted fill,
/// specular rim highlight, and soft ambient elevation.
class TokenGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? borderColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  const TokenGlassCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = AppSpacing.radiusLg,
    this.borderColor,
    this.backgroundColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    final fillGradient = backgroundColor != null
        ? null
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    cs.surfaceContainer.withValues(alpha: 0.72),
                    cs.surfaceContainerLow.withValues(alpha: 0.56),
                  ]
                : [
                    Colors.white.withValues(alpha: 0.78),
                    Colors.white.withValues(alpha: 0.58),
                  ],
          );

    final rimColor = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.85));

    final inner = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding ?? AppSpacing.cardPadding,
          decoration: BoxDecoration(
            color: backgroundColor,
            gradient: fillGradient,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: rimColor, width: 1),
          ),
          child: child,
        ),
      ),
    );

    final wrapped = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: inner,
    );

    if (onTap == null) return wrapped;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: wrapped,
      ),
    );
  }
}
