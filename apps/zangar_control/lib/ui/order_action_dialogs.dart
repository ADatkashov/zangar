import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../order_actions/order_actions_api.dart';
import 'strings.dart';

/// New client-generated key (8–64 URL-safe characters) for one operator decision.
String newIdempotencyKey() {
  final r = Random.secure();
  return 'ctl-${List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join()}';
}

String orderActionError(Strings s, Object e) {
  if (e is ControlApiException) {
    if (e.forbidden) return s['oaNoPerm'];
    return switch (e.code) {
      'invalid_state' => s['oaInvalidState'],
      'slot_taken' => s['oaSlotTaken'],
      'invalid_reason' => s['oaReasonInvalid'],
      _ => s['oaFailed'],
    };
  }
  return s['oaFailed'];
}

bool validReason(String v) => v.trim().length >= 5 && v.trim().length <= 300;

/// Cancel (046) or reschedule (045) of one order. The same idempotency key is reused while the submitted payload is
/// unchanged (a retry after a timeout cannot cancel twice); a changed payload gets a new key. Resolves true on success.
class OrderActionDialog extends StatefulWidget {
  const OrderActionDialog({
    super.key,
    required this.orderId,
    required this.api,
    required this.cancel,
    required this.current,
  });
  final String orderId;
  final OrderActionsApi api;
  final bool cancel;
  final DateTime current;

  @override
  State<OrderActionDialog> createState() => _OrderActionDialogState();
}

class _OrderActionDialogState extends State<OrderActionDialog> {
  final _reason = TextEditingController();
  String _category = orderCancelCategories.first;
  DateTime? _slot;
  bool _busy = false;
  String? _error;
  String? _key;
  String? _keyPayload;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickSlot() async {
    final now = DateTime.now();
    final base = widget.current.isAfter(now) ? widget.current : now;
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now,
      lastDate: now.add(const Duration(days: 180)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    setState(
      () => _slot = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    final slot = _slot;
    if (!validReason(_reason.text)) {
      setState(() => _error = s['oaReasonInvalid']);
      return;
    }
    if (!widget.cancel && (slot == null || !slot.isAfter(DateTime.now()))) {
      setState(() => _error = s['oaPickSlot']);
      return;
    }
    final payload = widget.cancel
        ? '$_category|${_reason.text.trim()}'
        : '${slot!.toUtc().toIso8601String()}|${_reason.text.trim()}';
    if (_key == null || _keyPayload != payload) {
      _key = newIdempotencyKey();
      _keyPayload = payload;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.cancel) {
        await widget.api.cancel(
          widget.orderId,
          idempotencyKey: _key!,
          category: _category,
          reason: _reason.text,
        );
      } else {
        await widget.api.reschedule(
          widget.orderId,
          idempotencyKey: _key!,
          slot: slot!,
          reason: _reason.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = orderActionError(s, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return AlertDialog(
      title: Text(widget.cancel ? s['oaCancel'] : s['oaReschedule']),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.cancel) ...[
              DropdownButtonFormField<String>(
                key: const Key('oa-category'),
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(labelText: s['oaCategory']),
                items: [
                  for (final c in orderCancelCategories)
                    DropdownMenuItem(
                      value: c,
                      child: Text(
                        s['oaCat_$c'],
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: ZSpace.sm),
              Text(
                s['oaCancelNote'],
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
            ] else
              OutlinedButton.icon(
                key: const Key('oa-pick-slot'),
                onPressed: _busy ? null : _pickSlot,
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  _slot == null ? s['oaPickSlot'] : formatWhen(s.lang, _slot!),
                ),
              ),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('oa-reason'),
              controller: _reason,
              maxLength: 300,
              maxLines: 3,
              enabled: !_busy,
              decoration: InputDecoration(labelText: s['oaReason']),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('oa-error'),
                style: t.bodyMedium?.copyWith(
                  color: z.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('oa-keep'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(s['oaKeep']),
        ),
        FilledButton(
          key: const Key('oa-confirm'),
          onPressed: _busy ? null : _submit,
          child: Text(
            widget.cancel ? s['oaConfirmCancel'] : s['oaConfirmResched'],
          ),
        ),
      ],
    );
  }
}
