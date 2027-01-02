import '../jobs/models.dart';

/// Whether a job may be completed: it needs a price the customer approved.
enum CompletionGate { open, missing, pending, rejected }

/// The server's agreed amount of the order; [known] false when it could not be asked, so the server decides.
typedef AgreedPrice = ({bool known, int? tenge});

/// Only an approved `estimate` counts, not approved extra work. A fixed-price order needs none: the job carries no
/// price type, so it is read from the agreed amount, which the server has for a fixed price or an approval only.
/// Anything unclear stays open: the server refuses with `estimate_required` / `estimate_pending`.
CompletionGate completionGate(List<Estimate> estimates, AgreedPrice price) {
  if (estimates.any((e) => e.status == EstimateStatus.proposed)) return CompletionGate.pending;
  if (estimates.any((e) => e.status == EstimateStatus.approved && e.kind == EstimateKind.estimate)) return CompletionGate.open;
  if (!price.known || price.tenge != null) return CompletionGate.open;
  return estimates.any((e) => e.status == EstimateStatus.rejected) ? CompletionGate.rejected : CompletionGate.missing;
}
