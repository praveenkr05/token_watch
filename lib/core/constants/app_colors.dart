import 'package:material_ui/material_ui.dart';

/// Fintech-Editorial Mint & Forest palette inspired by minimalist banking
/// and modern travel discovery apps.
class AppColors {
  AppColors._();

  // ── Signature Brand Accents (Botanical Mint & Forest Slate) ────
  static const Color accentDark = Color(0xFF22C58B); // Luminous Mint
  static const Color accentLight = Color(0xFF16A368); // Fresh Emerald Mint
  static const Color forestCard = Color(0xFF102A24); // Deep Forest Hero Card
  static const Color forestCardEnd = Color(0xFF173D34);
  static const Color secondaryDark = Color(0xFF34D399);
  static const Color secondaryLight = Color(0xFF102A24); // Deep Forest Pill
  static const Color accentMutedDark = Color(0xFF14352B);
  static const Color accentMutedLight = Color(0xFFE6F7F0);
  static const Color onAccent = Color(0xFFFFFFFF);

  // Backward-compatible aliases
  static const Color primary = accentLight;
  static const Color onPrimary = onAccent;

  // ── Dark Surfaces ──────────────────────────────────────────────
  static const Color bgDark = Color(0xFF0B100F);
  static const Color bgSecondaryDark = Color(0xFF111816);
  static const Color cardDark = Color(0xFF16201D);
  static const Color elevatedDark = Color(0xFF1E2B27);
  static const Color borderDark = Color(0xFF263631);
  static const Color borderSubtleDark = Color(0xFF1D2925);
  static const Color textPrimaryDark = Color(0xFFF3F6F5);
  static const Color textSecondaryDark = Color(0xFF9AA8A3);
  static const Color textTertiaryDark = Color(0xFF6B7974);

  // Backward-compatible aliases
  static const Color surfaceDark = bgDark;
  static const Color surfaceDarkElevated = cardDark;
  static const Color onSurfaceDark = textPrimaryDark;
  static const Color onSurfaceVariantDark = textSecondaryDark;

  // ── Light Surfaces (Warm Mist & Frosted White) ─────────────────
  static const Color bgLight = Color(0xFFF4F6F5);
  static const Color bgSecondaryLight = Color(0xFFECEFED);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color elevatedLight = Color(0xFFE9EEEC);
  static const Color borderLight = Color(0xFFE1E7E4);
  static const Color borderSubtleLight = Color(0xFFEDF1EF);
  static const Color textPrimaryLight = Color(0xFF111816);
  static const Color textSecondaryLight = Color(0xFF64706B);
  static const Color textTertiaryLight = Color(0xFF919D98);

  // Backward-compatible aliases
  static const Color surfaceLight = bgLight;
  static const Color surfaceLightElevated = cardLight;
  static const Color onSurfaceLight = textPrimaryLight;
  static const Color onSurfaceVariantLight = textSecondaryLight;

  // ── Semantic Status ────────────────────────────────────────────
  static const Color success = Color(0xFF16A368);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF0D9488);

  // ── Usage Levels ───────────────────────────────────────────────
  static const Color usageGreen = Color(0xFF16A368);
  static const Color usageYellow = Color(0xFFD97706);
  static const Color usageRed = Color(0xFFDC2626);
  static const Color usageDarkRed = Color(0xFF991B1B);

  // ── Charts ─────────────────────────────────────────────────────
  static const List<Color> chartGradient = [accentLight, Color(0xFF22C58B)];
  static const List<Color> chartSeries = [
    Color(0xFF16A368),
    Color(0xFF102A24),
    Color(0xFF0D9488),
    Color(0xFFD97706),
    Color(0xFF2563EB),
    Color(0xFF6366F1),
  ];
}
