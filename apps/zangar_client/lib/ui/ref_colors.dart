/// Colours of the approved Client mock-ups that several screens share and `zangar_design` has no token for.
library;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Error text, borders and destructive actions.
const refDanger = Color(0xFFD92D20);

/// The softer danger tone of the order and checkout mock-ups.
const refDangerSoft = Color(0xFFD93A3A);

/// Rating stars.
const refStar = Color(0xFFF5A623);

/// Violet of the welcome/sign-out artwork and its shadows.
const refViolet = Color(0xFF6D28D9);

/// Full-width call to action of the guest screens: flat in V2, the pair keeps the decoration's shape.
const refCtaGradient = [ZV2.primary, ZV2.primary];

/// Icon tiles of the welcome screen.
const refTileGradient = [Color(0xFF8B5CF6), refViolet];

/// Text on a filled accent chip. The dark theme's accent is light, so white would be unreadable there.
Color onAccent(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? ZHomeColors.of(context).page : Colors.white;
