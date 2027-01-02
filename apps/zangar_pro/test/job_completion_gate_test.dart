import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_completion_gate.dart';

Estimate _e(EstimateStatus status, [EstimateKind kind = EstimateKind.estimate]) =>
    Estimate(id: 'e', kind: kind, title: 't', amountTenge: 100, status: status);

void main() {
  const none = (known: true, tenge: null);
  const agreed = (known: true, tenge: 100);
  const unknown = (known: false, tenge: null);

  test('an approved estimate opens completion', () {
    expect(completionGate([_e(EstimateStatus.approved)], agreed), CompletionGate.open);
  });

  test('a pending proposal blocks, whatever else is agreed', () {
    final list = [_e(EstimateStatus.approved), _e(EstimateStatus.proposed, EstimateKind.extra)];
    expect(completionGate(list, agreed), CompletionGate.pending);
  });

  test('nothing agreed: missing, or rejected when the customer refused', () {
    expect(completionGate(const [], none), CompletionGate.missing);
    expect(completionGate([_e(EstimateStatus.withdrawn)], none), CompletionGate.missing);
    expect(completionGate([_e(EstimateStatus.rejected)], none), CompletionGate.rejected);
  });

  test('a fixed price needs no estimate; an unanswered price question is left to the server', () {
    expect(completionGate(const [], agreed), CompletionGate.open);
    expect(completionGate(const [], unknown), CompletionGate.open);
  });
}
