import '../../../marketing/ops/store_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';

/// One validation problem as a line: `RU · title: too long (41/30)`.
String problemText(Loc l, StoreProblem p) {
  final detail = p.limit != null ? ' (${p.length}/${p.limit})' : (p.match != null ? ' «${p.match}»' : '');
  return '${p.locale.toUpperCase()} · ${codeLabel(l, 'mk.store.f', p.field)}: ${codeLabel(l, 'mk.store.p', p.code)}$detail';
}
