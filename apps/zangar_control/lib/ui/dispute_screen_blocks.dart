part of 'dispute_screen.dart';

/// The read-only blocks of the dispute card.
extension _DisputeBlocks on _DisputeScreenState {
  /// The explanation and, for an order that was unfinished, what the decision did to it.
  String _outcomeText(BuildContext context) {
    final d = _dispute;
    final status = _case?.orderStatus;
    final amount = _offers?.where(isOperatorAmount).lastOrNull?.amountTenge;
    final order = d.status == DisputeStatus.rejected && status == 'in_progress'
        ? dv(context, 'orderStays')
        : d.status != DisputeStatus.resolved
        ? null
        : status == 'cancelled'
        ? dv(context, 'orderCancelled')
        : status == 'completed' && amount != null
        ? dv(context, 'orderCompleted').replaceFirst('{amount}', formatTenge(amount))
        : null;
    final note = d.resolution ?? '';
    return [if (note.isNotEmpty) '${dv(context, 'note')}: $note', ?order].join('\n');
  }

  /// Both sides' messages in order. The frames draw no operator composer here.
  Widget _threadBlock(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final thread = _thread ?? const <ThreadMessage>[];
    String author(String role) => switch (role) {
      'consumer' => s['supClient'],
      'pro' => s['dspExecutor'],
      'business' => dv(context, 'companyAuthor'),
      _ => s['supSupport'],
    };
    return Column(
      key: const Key('dispute-positions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_threadFailed)
          Row(
            children: [
              Expanded(
                child: Text(s['dirFailed'], style: ZV31Text.body.copyWith(color: z.dangerFg)),
              ),
              TextButton(onPressed: _loadThread, child: Text(s['retry'])),
            ],
          )
        else if (_thread != null && thread.isEmpty)
          Text(s['dspNoMessages'], style: ZV31Text.caption.copyWith(color: z.inkMuted))
        else
          for (final m in thread)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: V31Message(author: '${author(m.authorRole)} · ${formatWhen(s.lang, m.createdAt)}', body: m.body),
            ),
      ],
    );
  }
}
