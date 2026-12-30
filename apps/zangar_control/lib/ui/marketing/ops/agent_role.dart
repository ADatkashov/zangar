import '../../../marketing/ops/agents_api.dart';
import '../../localization/loc.dart';

/// The agent's purpose: translated for the registry Control knows, else the server's text.
String agentRole(Loc l, Agent a) {
  final key = 'ma.role.${a.id}';
  final text = l[key];
  return text == key ? a.role : text;
}
