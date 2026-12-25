import 'package:material_ui/material_ui.dart';

/// Named clinical color palette tokens for P&O Clinical Studio.
///
/// Designed for calm, glare-free clinical readability in both daylight wards
/// and dimly lit fabrication workshops.
class AppColors {
  AppColors._();

  // Light theme base & surfaces
  static const Color lightCanvas = Color(0xFFF6F8F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEDF2F4);
  static const Color lightBorder = Color(0xFFE2E8EE);
  static const Color lightTextPrimary = Color(0xFF14222B);
  static const Color lightTextSecondary = Color(0xFF4F6472);

  // Dark theme base & surfaces
  static const Color darkCanvas = Color(0xFF0D1419);
  static const Color darkSurface = Color(0xFF152028);
  static const Color darkSurfaceAlt = Color(0xFF1C2B36);
  static const Color darkBorder = Color(0xFF243440);
  static const Color darkTextPrimary = Color(0xFFEAF1F5);
  static const Color darkTextSecondary = Color(0xFF9FB2BF);

  // Brand clinical accents
  static const Color primaryLight = Color(0xFF0F6B73); // Deep clinical teal
  static const Color primaryDark = Color(0xFF4CC2CC); // Luminous teal
  static const Color secondaryLight = Color(0xFF335C81); // Steel blue
  static const Color secondaryDark = Color(0xFF8FB4D9);

  // Semantic clinical states
  static const Color statusSuccess = Color(0xFF1E7E5A);
  static const Color statusWarning = Color(0xFFB45309);
  static const Color statusDanger = Color(0xFFB91C1C);
  static const Color statusInfo = Color(0xFF2563EB);
}
