import 'support/shell_captures.dart';
import 'support/jobstate_captures.dart';
import 'support/jobs_captures.dart';
import 'support/workspace_captures.dart';
import 'support/completion_captures.dart';
import 'support/payment_captures.dart';
import 'support/schedule_captures.dart';
import 'support/price_captures.dart';
import 'support/v31_profile_captures.dart';
import 'support/time_off_captures.dart';
import 'support/today_captures.dart';
import 'support/v31_comms_captures.dart';

void main() {
  registerShellCaptures();
  registerJobsCaptures();
  registerWorkspaceCaptures();
  registerCompletionCaptures();
  registerPaymentCaptures();
  registerScheduleCaptures();
  registerPriceCaptures();
  registerV31ProfileCaptures();
  registerTodayCaptures();
  registerV31CommsCaptures();
  registerJobStateCaptures();
  registerTimeOffCaptures();
}
