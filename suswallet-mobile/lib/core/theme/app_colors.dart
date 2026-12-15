import 'package:flutter/material.dart';

/// SUSWallet brand and light-mode colors taken from the Step 2.1 wireframes.
class AppColors {
  AppColors._();

  static const navy = Color(0xFF0A2467);
  static const navySoft = Color(0xFF2C4583);
  static const primary = Color(0xFF2F87E8);
  static const primarySoft = Color(0xFFE6F0FC);

  static const shuttle = Color(0xFF06B6E2);
  static const cafeteria = Color(0xFF45D5AE);
  static const printing = Color(0xFFF15B5B);

  static const success = Color(0xFF1FAF7A);
  static const successSoft = Color(0xFFE3F6EE);
  static const danger = Color(0xFFE5484D);
  static const dangerSoft = Color(0xFFFDECEC);

  static const background = Color(0xFFE9EAEE);
  static const surface = Colors.white;
  static const field = Color(0xFFF3F4F8);
  static const fieldBorder = Color(0xFFE3E5EC);
  static const divider = Color(0xFFEDEEF2);
  static const infoNote = Color(0xFFDCE2EC);

  static const textPrimary = navy;
  static const textMuted = Color(0xFF8A8F9C);
  static const textSubtle = Color(0xFFB4B8C3);
}

/// Theme-adaptive surface, text, and container tokens for light and dark mode.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.headerBackground,
    required this.field,
    required this.fieldBorder,
    required this.divider,
    required this.infoNote,
    required this.textPrimary,
    required this.textMuted,
    required this.textSubtle,
    required this.primarySoft,
    required this.successSoft,
    required this.dangerSoft,
    required this.cardShadowColor,
  });

  final bool isDark;
  final Color background;
  final Color surface;
  final Color headerBackground;
  final Color field;
  final Color fieldBorder;
  final Color divider;
  final Color infoNote;
  final Color textPrimary;
  final Color textMuted;
  final Color textSubtle;
  final Color primarySoft;
  final Color successSoft;
  final Color dangerSoft;
  final Color cardShadowColor;

  static const light = AppPalette(
    isDark: false,
    background: Color(0xFFE9EAEE),
    surface: Color(0xFFFFFFFF),
    headerBackground: Color(0xFF0A2467),
    field: Color(0xFFF3F4F8),
    fieldBorder: Color(0xFFE3E5EC),
    divider: Color(0xFFEDEEF2),
    infoNote: Color(0xFFDCE2EC),
    textPrimary: Color(0xFF0A2467),
    textMuted: Color(0xFF8A8F9C),
    textSubtle: Color(0xFFB4B8C3),
    primarySoft: Color(0xFFE6F0FC),
    successSoft: Color(0xFFE3F6EE),
    dangerSoft: Color(0xFFFDECEC),
    cardShadowColor: Color(0x0F0A2467),
  );

  static const dark = AppPalette(
    isDark: true,
    background: Color(0xFF0B1220),
    surface: Color(0xFF131D31),
    headerBackground: Color(0xFF081844),
    field: Color(0xFF1B2740),
    fieldBorder: Color(0xFF2A3B5E),
    divider: Color(0xFF22304C),
    infoNote: Color(0xFF192844),
    textPrimary: Color(0xFFF1F5FB),
    textMuted: Color(0xFF9AA6BC),
    textSubtle: Color(0xFF6B7892),
    primarySoft: Color(0xFF1A2F52),
    successSoft: Color(0xFF133329),
    dangerSoft: Color(0xFF3A1B22),
    cardShadowColor: Color(0x33000000),
  );

  @override
  AppPalette copyWith({
    bool? isDark,
    Color? background,
    Color? surface,
    Color? headerBackground,
    Color? field,
    Color? fieldBorder,
    Color? divider,
    Color? infoNote,
    Color? textPrimary,
    Color? textMuted,
    Color? textSubtle,
    Color? primarySoft,
    Color? successSoft,
    Color? dangerSoft,
    Color? cardShadowColor,
  }) {
    return AppPalette(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      headerBackground: headerBackground ?? this.headerBackground,
      field: field ?? this.field,
      fieldBorder: fieldBorder ?? this.fieldBorder,
      divider: divider ?? this.divider,
      infoNote: infoNote ?? this.infoNote,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      textSubtle: textSubtle ?? this.textSubtle,
      primarySoft: primarySoft ?? this.primarySoft,
      successSoft: successSoft ?? this.successSoft,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      cardShadowColor: cardShadowColor ?? this.cardShadowColor,
    );
  }

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      headerBackground:
      Color.lerp(headerBackground, other.headerBackground, t)!,
      field: Color.lerp(field, other.field, t)!,
      fieldBorder: Color.lerp(fieldBorder, other.fieldBorder, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      infoNote: Color.lerp(infoNote, other.infoNote, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textSubtle: Color.lerp(textSubtle, other.textSubtle, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      cardShadowColor: Color.lerp(cardShadowColor, other.cardShadowColor, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}