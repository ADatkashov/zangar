import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'onboarding_api.dart';
import 'onboarding_frame.dart';
import 'onboarding_text.dart';

Widget _stack(List<Widget> children) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 8,
  children: children,
);

/// «30 дек, 09:12» in the device's time, or null when the server sent no date.
String? _sentAt(BuildContext context, Object? value) {
  final at = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (at == null) return null;
  final language = Localizations.localeOf(context).languageCode;
  final month = (language == 'kk' ? monthsKk : language == 'en' ? monthsEn : monthsRu)[at.month - 1];
  String two(int n) => n.toString().padLeft(2, '0');
  return '${at.day} $month, ${two(at.hour)}:${two(at.minute)}';
}

/// «Заявка на проверке» (127:140563). [error] is a failed refresh.
class PendingApplication extends StatelessWidget {
  const PendingApplication({
    super.key,
    required this.application,
    required this.busy,
    required this.error,
    required this.refresh,
    required this.signOut,
  });
  final OnboardingData application;
  final bool busy;
  final String? error;
  final VoidCallback refresh;
  final VoidCallback signOut;

  @override
  Widget build(BuildContext context) {
    String text(String k) => onboardingText(context, k);
    final status = application['status'];
    // The stages the server's status says are behind, and the one in progress (none while it only waits in the queue).
    final (done, current) = switch (status) {
      'UNDER_REVIEW' => (1, 1),
      'APPROVED' => (3, 3),
      _ => (1, null),
    };
    ZV31StepState state(int index) => index < done
        ? ZV31StepState.done
        : index == current
        ? ZV31StepState.current
        : ZV31StepState.next;
    return OnboardingFrame(
      title: null,
      busy: busy,
      footer: _stack([
        if (error != null) ZV31Banner(text: text(error!), tone: ZV31Tone.danger),
        ZV31Button(label: text('refresh'), style: ZV31ButtonStyle.secondary, onPressed: busy ? null : refresh),
        ZV31Button(label: text('logout'), style: ZV31ButtonStyle.text, medium: true, onPressed: busy ? null : signOut),
      ]),
      children: [
        const SizedBox(height: 32),
        ZV31State.empty(title: text('pending'), body: text('pendingHint'), glyph: ZV31Glyph.clock),
        const SizedBox(height: 16),
        for (final (index, key) in ['submitted', 'underReview', 'decision', 'activation'].indexed)
          ZV31TimelineItem(
            title: text(key),
            state: state(index),
            time: index == 0
                ? _sentAt(context, application['submittedAt'])
                : index == 1 && state(index) != ZV31StepState.done
                ? text('reviewTime')
                : null,
          ),
      ],
    );
  }
}

/// «Нужно исправить данные» (127:140576): the moderator's reason and list of corrections, as the server sent them.
class RejectedApplication extends StatelessWidget {
  const RejectedApplication({
    super.key,
    required this.application,
    required this.busy,
    required this.error,
    required this.edit,
    required this.support,
    required this.signOut,
  });
  final OnboardingData application;
  final bool busy;
  final String? error;
  final VoidCallback edit;
  final VoidCallback support;
  final VoidCallback signOut;

  @override
  Widget build(BuildContext context) {
    String text(String k) => onboardingText(context, k);
    final z = ZV31.of(context);
    final reason = application['rejectionReason']?.toString() ?? '';
    final corrections = application['corrections'] as List? ?? const [];
    return OnboardingFrame(
      title: null,
      busy: busy,
      footer: _stack([
        if (error != null) ZV31Banner(text: text(error!), tone: ZV31Tone.danger),
        ZV31Button(label: text('fix'), onPressed: busy ? null : edit),
        ZV31Button(label: text('support'), style: ZV31ButtonStyle.secondary, onPressed: busy ? null : support),
        ZV31Button(label: text('logout'), style: ZV31ButtonStyle.text, medium: true, onPressed: busy ? null : signOut),
      ]),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZV31StatusTag(text('rejectedTag'), tone: ZV31Tone.danger),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(text('rejected'), style: ZV31Text.headline.copyWith(color: z.ink)),
        ),
        const SizedBox(height: 16),
        if (reason.isNotEmpty) ...[
          ZV31Banner(title: text('reason'), text: reason, tone: ZV31Tone.danger),
          const SizedBox(height: 16),
        ],
        if (corrections.isNotEmpty) ...[
          Text(text('corrections'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final correction in corrections)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• $correction', style: ZV31Text.body.copyWith(color: z.ink)),
            ),
          const SizedBox(height: 16),
        ],
        Text(text('rejectedNote'), style: ZV31Text.body.copyWith(color: z.inkMuted)),
      ],
    );
  }
}

/// «Компания подключена» (127:140587).
class ActiveApplication extends StatelessWidget {
  const ActiveApplication({super.key, required this.busy, required this.error, required this.open});
  final bool busy;
  final String? error;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    String text(String k) => onboardingText(context, k);
    return OnboardingFrame(
      title: null,
      centered: true,
      busy: busy,
      footer: _stack([
        if (error != null) ZV31Banner(text: text(error!), tone: ZV31Tone.danger),
        ZV31Button(key: const Key('open-cabinet'), label: text('cabinet'), onPressed: open),
      ]),
      children: [ZV31State.empty(title: text('active'), body: text('activeHint'), glyph: ZV31Glyph.checkCircle)],
    );
  }
}
