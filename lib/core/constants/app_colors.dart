import 'package:material_ui/material_ui.dart';

/// Midnight Plum & Warm Amber palette derived from the Token Watch hourglass logo.
class AppColors {
  AppColors._();

  // ── Signature Brand Accents (Midnight Plum, Iris & Champagne Bronze) ──
  static const Color accentDark = Color(0xFF9D84FF); // Soft Luminous Iris
  static const Color accentLight = Color(0xFF5B21B6); // Royal Plum Indigo
  static const Color heroCardStart = Color(0xFF1D0F38); // Midnight Plum
  static const Color heroCardEnd = Color(0xFF361B66); // Royal Indigo
  static const Color forestCard = heroCardStart; // Backward-compatible alias
  static const Color forestCardEnd = heroCardEnd; // Backward-compatible alias
  static const Color secondaryDark =
      Color(0xFFD99B66); // Muted Champagne Bronze
  static const Color secondaryLight = Color(0xFF1E113A); // Deep Plum Pill
  static const Color accentMutedDark = Color(0xFF2B1C42);
  static const Color accentMutedLight = Color(0xFFEDE9FE);
  static const Color onAccent = Color(0xFFFFFFFF);

  // Backward-compatible aliases
  static const Color primary = accentLight;
  static const Color onPrimary = onAccent;

  // ── Dark Surfaces (Obsidian Plum) ──────────────────────────────
  static const Color bgDark = Color(0xFF0B0814);
  static const Color bgSecondaryDark = Color(0xFF120D20);
  static const Color cardDark = Color(0xFF171128);
  static const Color elevatedDark = Color(0xFF211938);
  static const Color borderDark = Color(0xFF2D234A);
  static const Color borderSubtleDark = Color(0xFF221A3A);
  static const Color textPrimaryDark = Color(0xFFF6F4FA);
  static const Color textSecondaryDark = Color(0xFFA79EC0);
  static const Color textTertiaryDark = Color(0xFF73698E);

  // Backward-compatible aliases
  static const Color surfaceDark = bgDark;
  static const Color surfaceDarkElevated = cardDark;
  static const Color onSurfaceDark = textPrimaryDark;
  static const Color onSurfaceVariantDark = textSecondaryDark;

  // ── Light Surfaces (Alabaster Lavender) ────────────────────────
  static const Color bgLight = Color(0xFFF6F4FA);
  static const Color bgSecondaryLight = Color(0xFFEDEAF5);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color elevatedLight = Color(0xFFE7E2F2);
  static const Color borderLight = Color(0xFFDCD6EA);
  static const Color borderSubtleLight = Color(0xFFECE8F5);
  static const Color textPrimaryLight = Color(0xFF140E24);
  static const Color textSecondaryLight = Color(0xFF5D5475);
  static const Color textTertiaryLight = Color(0xFF8C82A6);

  // Backward-compatible aliases
  static const Color surfaceLight = bgLight;
  static const Color surfaceLightElevated = cardLight;
  static const Color onSurfaceLight = textPrimaryLight;
  static const Color onSurfaceVariantLight = textSecondaryLight;

  // ── Semantic Status ────────────────────────────────────────────
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF6366F1);

  // ── Usage Levels ───────────────────────────────────────────────
  static const Color usageGreen = Color(0xFF10B981);
  static const Color usageYellow = Color(0xFFF59E0B);
  static const Color usageRed = Color(0xFFEF4444);
  static const Color usageDarkRed = Color(0xFF991B1B);

  // ── Charts ─────────────────────────────────────────────────────
  static const List<Color> chartGradient = [
    Color(0xFF6D28D9),
    Color(0xFF9D84FF),
  ];
  static const List<Color> chartSeries = [
    Color(0xFF6D28D9),
    Color(0xFF9D84FF),
    Color(0xFFD99B66),
    Color(0xFF10B981),
    Color(0xFF0EA5E9),
    Color(0xFFEC4899),
  ];
}
