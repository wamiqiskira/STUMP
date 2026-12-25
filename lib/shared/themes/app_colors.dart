import 'package:material_ui/material_ui.dart';

/// Botanical clinical color palette inspired by mindovermeter.com.
///
/// Calm warm-cream surfaces and deep forest-green accents for daylight clinics,
/// paired with deep pine-slate surfaces and luminous mint accents for dark workshops.
class AppColors {
  AppColors._();

  // Light theme base & surfaces (warm cream / crisp white)
  static const Color lightCanvas = Color(0xFFF8F9F3);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEEE9DE);
  static const Color lightBorder = Color(0xFFD2DBD0);
  static const Color lightTextPrimary = Color(0xFF172821);
  static const Color lightTextSecondary = Color(0xFF47584F);

  // Dark theme base & surfaces (deep pine-slate)
  static const Color darkCanvas = Color(0xFF10201B);
  static const Color darkSurface = Color(0xFF182D26);
  static const Color darkSurfaceAlt = Color(0xFF203A31);
  static const Color darkBorder = Color(0xFF335045);
  static const Color darkTextPrimary = Color(0xFFF4F7ED);
  static const Color darkTextSecondary = Color(0xFFC1D2C7);

  // Brand botanical accents (mindovermeter.com)
  static const Color primaryLight = Color(0xFF205641); // Deep forest green
  static const Color primaryDark = Color(0xFF2BD9A8); // Luminous mint
  static const Color secondaryLight = Color(0xFF2F6C53); // Sage forest
  static const Color secondaryDark = Color(0xFF7FE9CD); // Soft mint

  // Semantic clinical states
  static const Color statusSuccess = Color(0xFF0E7A52);
  static const Color statusWarning = Color(0xFFB25000);
  static const Color statusDanger = Color(0xFFC1121F);
  static const Color statusInfo = Color(0xFF1D4FD8);
}
