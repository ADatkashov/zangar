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

  /// Both sides' messages in order, and the operator's composer while the dispute is open.
  Widget _threadBlock(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final d = _dispute;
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
        V31Heading(s['dspPositionsTitle']),
        const SizedBox(height: 4),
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
        if (d.isOpen && AccessScope.can(context, Perm.disputesResolve)) ...[
          SizedBox(key: _messageKey, height: 8),
          TextField(
            key: const Key('dispute-message-input'),
            controller: _message,
            focusNode: _messageFocus,
            maxLength: 1000,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: s['dspWriteMsg'],
              counterText: '',
              suffixIcon: IconButton(
                key: const Key('dispute-message-send'),
                tooltip: s['dspSend'],
                onPressed: _sendingMessage ? null : _sendMessage,
                icon: const Icon(Icons.send_outlined),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
