
import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFF00A388);
  static const primaryDark = Color(0xFF0B3D3A);
  static const income = Color(0xFF2E9E6B);
  static const expense = Color(0xFFF2545B);
  static const accent = Color(0xFFFFB020);

  static const primarySoft = Color(0xFFE6F6F3);
  static const background = Color(0xFFF5F8F7);
  static const surface = Colors.white;
  static const textDark = Color(0xFF1B2B2A);
  static const textMuted = Color(0xFF7A8C8A);
  static const border = Color(0xFFDCE5E3);

  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>()!;
  }
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color background;
  final Color surface;
  final Color textDark;
  final Color textMuted;
  final Color border;
  final Color primarySoft;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.textDark,
    required this.textMuted,
    required this.border,
    required this.primarySoft,
  });

  static const light = AppPalette(
    background: Color(0xFFF5F8F7),
    surface: Colors.white,
    textDark: Color(0xFF1B2B2A),
    textMuted: Color(0xFF7A8C8A),
    border: Color(0xFFDCE5E3),
    primarySoft: Color(0xFFE6F6F3),
  );

  static const dark = AppPalette(
    background: Color(0xFF121A19),
    surface: Color(0xFF1D2927),
    textDark: Color(0xFFE8F0EE),
    textMuted: Color(0xFFA0B0AC),
    border: Color(0xFF354541),
    primarySoft: Color(0xFF24443D),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? textDark,
    Color? textMuted,
    Color? border,
    Color? primarySoft,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      textDark: textDark ?? this.textDark,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      primarySoft: primarySoft ?? this.primarySoft,
    );
  }

  @override
  AppPalette lerp(
    ThemeExtension<AppPalette>? other,
    double t,
  ) {
    if (other is! AppPalette) return this;

    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      textDark: Color.lerp(textDark, other.textDark, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
    );
  }
}
