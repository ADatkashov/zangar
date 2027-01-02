import '../../localization/loc.dart';
import '../marketing_format.dart';

/// Today in the business time zone (UTC+5), the zone budgets and the calendar are kept in.
DateTime businessNow() => DateTime.now().toUtc().add(const Duration(hours: 5));

String monthKey(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';

String scopeKeyLabel(Loc l, String scope, String key) => key.isEmpty
    ? l['mo.scope.$scope']
    : '${l['mo.scope.$scope']}: ${scope == 'channel' ? codeLabel(l, 'mcCh', key) : key}';
