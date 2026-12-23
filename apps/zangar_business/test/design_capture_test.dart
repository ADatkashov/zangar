import 'orders_captures.dart';
import 'services_captures.dart';
import 'signin_captures.dart';
import 'team_captures.dart';
import 'workspace_captures.dart';

void main() {
  registerWorkspaceCaptures();
  registerOrdersCaptures();
  registerTeamCaptures();
  registerServicesCaptures();
  registerSignInCaptures();
}
