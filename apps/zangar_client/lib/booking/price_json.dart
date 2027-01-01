import 'models.dart';

/// A price the master proposed, as `/booking-requests/{id}/estimates` returns it.
PriceProposal priceFromJson(Map<String, dynamic> j) => PriceProposal(
      id: j['id'] as String,
      kind: j['kind'] == 'extra' ? PriceKind.extra : PriceKind.estimate,
      title: j['title'] as String,
      amountTenge: (j['amountTenge'] as num).toInt(),
      note: j['note'] as String?,
      revision: j['revision'] as int?,
      status: switch (j['status']) {
        'approved' => PriceStatus.approved,
        'rejected' => PriceStatus.rejected,
        'withdrawn' => PriceStatus.withdrawn,
        _ => PriceStatus.proposed,
      },
      items: [
        for (final l in (j['lines'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>())
          PriceItem(title: l['title'] as String, qty: (l['qty'] as num).toInt(), unit: (l['unit'] as String?) ?? '', totalTenge: (l['lineTotalTenge'] as num).toInt()),
      ],
    );
