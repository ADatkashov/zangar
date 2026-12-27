import '../jobs/models.dart';

/// Whether a silent re-read brought anything new: rebuilding for nothing would reload the photo thumbnails.
bool sameJob(Job a, Job b) =>
    a.id == b.id &&
    a.status == b.status &&
    a.version == b.version &&
    a.slot == b.slot &&
    a.slotEnd == b.slotEnd &&
    a.street == b.street &&
    a.apartment == b.apartment &&
    a.note == b.note &&
    a.latitude == b.latitude &&
    a.longitude == b.longitude &&
    a.customerName == b.customerName &&
    a.cancelReasonCategory == b.cancelReasonCategory;

bool sameEstimates(List<Estimate> a, List<Estimate> b) => _same(a, b, (e) => (e.id, e.status, e.amountTenge));

bool samePhotos(List<JobPhoto> a, List<JobPhoto> b) => _same(a, b, (p) => (p.id, p.status));

bool _same<T>(List<T> a, List<T> b, Object Function(T) key) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (key(a[i]) != key(b[i])) return false;
  }
  return true;
}
