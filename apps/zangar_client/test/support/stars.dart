import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The star that gives [n] stars in the shared rating input, which has no per-star keys.
Finder star(int n) => find.descendant(of: find.byType(ZV31RatingInput), matching: find.byType(InkResponse)).at(n - 1);

/// The stars drawn as chosen in the rating input.
Finder filledStars() => find.descendant(of: find.byType(ZV31RatingInput), matching: find.byWidgetPredicate((w) => w is ZV31Icon && w.glyph == ZV31Glyph.star));
