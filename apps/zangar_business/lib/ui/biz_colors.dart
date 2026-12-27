import 'package:material_ui/material_ui.dart';

/// Business app palette: the colours that repeat across screens, named once.
/// Single-use illustration and component colours stay next to their component.
abstract final class BizColors {
  /// Primary violet of the Business references.
  static const brand = Color(0xFF7025EF);
  /// Tinted violet surface, dark theme.
  static const brandSurfaceDark = Color(0xFF2E2350);
  /// Tinted violet surface, light theme.
  static const brandSurface = Color(0xFFF1EBFF);
  /// Tinted panel, dark theme.
  static const brandPanelDark = Color(0xFF241A3F);
  /// Neutral violet fill of tracks and idle chips.
  static const brandTrack = Color(0xFFF1EEFB);
  /// Selected option fill, light theme.
  static const brandSelected = Color(0xFFF3EFFF);
  /// Initials avatar fill.
  static const brandAvatar = Color(0xFFEAE3FC);
  static const violetDeep = Color(0xFF5B21B6);
  static const violetSoft = Color(0xFF8B5CF6);
  static const violetMuted = Color(0xFFB79CF5);
  /// Primary violet of the dark theme.
  static const violetPale = Color(0xFFC4B5FD);
  static const violetInk = Color(0xFF2A1068);
  /// Success text and icons on light surfaces.
  static const success = Color(0xFF067647);
  static const successIcon = Color(0xFF079455);
  /// Availability dot and success gradients.
  static const successStrong = Color(0xFF16A34A);
  static const successBright = Color(0xFF22C55E);
  static const successSurface = Color(0xFFD9FBE7);
  static const successTint = Color(0xFFE8F8EE);
  static const successTintDark = Color(0xFF173325);
  static const danger = Color(0xFFE5484D);
  static const dangerSurface = Color(0xFFFDECEC);
  static const dangerSurfaceDark = Color(0xFF3A2430);
  /// Unread and busy markers.
  static const alert = Color(0xFFF43F5E);
  static const warning = Color(0xFFDC6803);
  static const warningText = Color(0xFFB45309);
  /// New-order urgency accent.
  static const urgent = Color(0xFFF4511E);
  static const warningSurface = Color(0xFFFDEBD7);
  static const warningSurfaceDark = Color(0xFF3A2A1A);
  static const warningTint = Color(0xFFFFF1E6);
  static const warningTintDark = Color(0xFF3A2A14);
  /// Rating star.
  static const star = Color(0xFFFFB400);
  static const info = Color(0xFF2F6FED);
  static const infoStrong = Color(0xFF2563EB);
  static const infoSurface = Color(0xFFEDF2F9);
  static const infoSurfaceDark = Color(0xFF1E2A3D);
  /// Text on the always-light search and close controls.
  static const ink = Color(0xFF1B1B3A);
  /// Unselected radio outline.
  static const radioIdle = Color(0xFFB9B4C8);
  static const shadow = Color(0x142A0C8C);
  static const shadowStrong = Color(0x1F2A0C8C);
}
