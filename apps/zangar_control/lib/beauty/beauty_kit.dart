import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_v31.dart';
import '../ui/strings.dart';

/// Localized text key of a refused or failed Beauty request.
String beautyErrorKey(Object error) {
  if (error is! BeautyException) return 'beautyErrGeneric';
  if (error.offline) return 'beautyErrOffline';
  return switch (error.code) {
    'forbidden' || 'http_403' => 'beautyErrForbidden',
    'client_not_found' => 'beautyErrClientNotFound',
    'operator_subject' => 'beautyErrOperatorSubject',
    'partner_member_exists' => 'beautyErrMemberExists',
    'invalid_timezone' => 'beautyErrTimezone',
    'invalid_partner_location' => 'beautyErrLocation',
    'validation_failed' => 'beautyErrValidation',
    'operator_exists' => 'beautyErrOperatorExists',
    'self_change_forbidden' => 'beautyErrSelf',
    'bootstrap_subject' => 'beautyErrBootstrap',
    'last_super_admin' => 'beautyErrLastAdmin',
    _ => 'beautyErrGeneric',
  };
}

/// A failed load: reason and Retry (no Retry where the operator simply may not).
class BeautyFailure extends StatelessWidget {
  const BeautyFailure({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final key = beautyErrorKey(error);
    final denied = key == 'beautyErrForbidden';
    return ZStateView(
      key: const Key('beauty-load-error'),
      icon: denied ? Icons.lock_outline : (key == 'beautyErrOffline' ? Icons.cloud_off_outlined : Icons.error_outline),
      title: s[key],
      message: s['beautyErrNote'],
      actionLabel: denied ? null : s['retry'],
      onAction: denied ? null : onRetry,
    );
  }
}

/// Loads once per [version] and shows loading, failure or the data. [builder] gets a reload callback.
class BeautyLoad<T> extends StatefulWidget {
  const BeautyLoad({super.key, required this.load, required this.builder, this.version});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;
  final Object? version;

  @override
  State<BeautyLoad<T>> createState() => _BeautyLoadState<T>();
}

class _BeautyLoadState<T> extends State<BeautyLoad<T>> {
  late Future<T> _future = widget.load();

  @override
  void didUpdateWidget(BeautyLoad<T> old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _future = widget.load();
  }

  void _reload() => setState(() {
        _future = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(key: Key('beauty-loading')));
          }
          if (snapshot.hasError) return BeautyFailure(error: snapshot.error!, onRetry: _reload);
          return widget.builder(context, snapshot.data as T, _reload);
        },
      );
}

/// Appointment statuses the service knows, in the order of a visit.
const beautyStatuses = [
  'pending', 'confirmed', 'declined', 'assigned', 'accepted', 'in_progress', 'completed', 'cancelled', 'no_show',
];

/// An unknown wire status is shown as is rather than hidden.
String beautyStatusLabel(Strings s, String status) => beautyStatuses.contains(status) ? s['beautyStatus_$status'] : status;

/// Asks for a reason (V3.1 127:247889); returns it, or null when the operator gave up. A [required] reason cannot be
/// left empty.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required bool required,
  required String action,
  String? body,
  String? hint,
  bool danger = false,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => PeopleTheme(
        builder: (_) => _ReasonDialog(title: title, required: required, action: action, body: body, hint: hint, danger: danger),
      ),
    );

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.required,
    required this.action,
    required this.body,
    required this.hint,
    required this.danger,
  });
  final String title;
  final bool required;
  final String action;
  final String? body;
  final String? hint;
  final bool danger;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final empty = widget.required && _text.text.trim().isEmpty;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: ZV31Text.title.copyWith(color: z.ink)),
              if (widget.body != null) ...[
                const SizedBox(height: 16),
                Text(widget.body!, style: ZV31Text.body.copyWith(color: z.inkMuted)),
              ],
              const SizedBox(height: 16),
              Text(s[widget.required ? 'beautyReason' : 'beautyReasonOptional'],
                  style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
              const SizedBox(height: 8),
              TextField(
                key: const Key('beauty-reason'),
                controller: _text,
                autofocus: true,
                maxLength: 500,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(counterText: '', hintText: widget.hint, hintMaxLines: 2),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(120, 48))),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(s['cancel']),
                  ),
                  FilledButton(
                    key: const Key('beauty-reason-ok'),
                    style: widget.danger
                        ? dangerSoftButton(context).copyWith(minimumSize: const WidgetStatePropertyAll(Size(180, 48)))
                        : const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(180, 48))),
                    onPressed: empty ? null : () => Navigator.of(context).pop(_text.text.trim()),
                    child: Text(widget.action),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Runs a write and reports a refusal in a snack bar. Returns whether it succeeded.
Future<bool> runBeauty(BuildContext context, Future<void> Function() action) async {
  final s = Strings.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on BeautyException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(s[beautyErrorKey(e)])));
    return false;
  }
}
