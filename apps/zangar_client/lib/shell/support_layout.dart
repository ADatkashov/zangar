import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import 'support_center.dart';

String supportCategoryLabel(Strings s, SupportCategory c) => switch (c) {
  SupportCategory.order => s['supportCatOrder'],
  SupportCategory.payment => s['supportCatPayment'],
  SupportCategory.app => s['supportCatApp'],
  SupportCategory.other => s['supportCatOther'],
};

IconData supportCategoryIcon(SupportCategory c) => switch (c) {
  SupportCategory.order => Icons.build_outlined,
  SupportCategory.payment => Icons.credit_card_outlined,
  SupportCategory.app => Icons.phone_android_outlined,
  SupportCategory.other => Icons.chat_bubble_outline_rounded,
};
