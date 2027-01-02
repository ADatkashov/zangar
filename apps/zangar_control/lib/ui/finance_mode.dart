part of 'finance_screen.dart';

/// Platform payment mode of the finance screen and the tabs that depend on it.
mixin _FinanceMode on State<FinanceScreen> {
  /// The lists this screen reads itself; the server-paged views refresh themselves.
  List<ControlPayment>? _items;
  Object? _error;
  bool _loading = true;
  bool _requested = false;
  Future<List<ControlPayout>>? _payoutsFuture;

  Future<void> _refreshLive() => Future.wait([
    if (_requested)
      silently(widget.api.payments, (items) {
        if (!mounted) return;
        setState(() {
          _items = items;
          _error = null;
          _loading = false;
        });
      }),
    if (_payoutsFuture != null)
      silently(widget.api.payouts, (payouts) {
        if (mounted) {
          setState(() {
            _payoutsFuture = SynchronousFuture(payouts);
          });
        }
      }),
  ]);

  /// Null while unknown (the online screens stay). [_modeLoading] holds the tabs until it answers once.
  String? _platformMode;
  bool _modeLoading = false;
  String? _statusFilter;
  String? _returnFilter;
  bool get _direct => _platformMode == 'direct';

  Future<void> _loadMode(FinanceApi api) async {
    String? mode;
    try {
      mode = (await api.paymentMode()).mode;
    } on Object {
      mode = null; // the mode tab shows the error and offers a retry
    }
    if (!mounted) return;
    setState(() {
      _platformMode = mode;
      _modeLoading = false;
    });
  }

  void _setMode(PaymentModeInfo info) {
    if (info.mode == _platformMode) return;
    setState(() => _platformMode = info.mode);
  }

  /// Returns and reconciliation exist in both modes: unfinished direct payments are still finished directly.
  Widget _tabChip(String key, String label, bool selected, VoidCallback onTap) => KeyedSubtree(
    key: Key(key),
    child: V31Chip(label: label, selected: selected, onTap: onTap),
  );

  List<Widget> _returnTabs(Loc l, int selected, void Function(int) select) => [
    if (_platformMode != null) ...[
      // In direct mode these are the only refunds there are.
      _tabChip('fin-tab-returns', l[_direct ? 'op.tabRefunds' : 'pay.returns.tab'], selected == 4, () => select(4)),
      _tabChip('fin-tab-reconciliation', l['pay.rec.tab'], selected == 5, () => select(5)),
    ],
  ];
}
