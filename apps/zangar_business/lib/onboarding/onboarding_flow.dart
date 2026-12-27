import 'package:zangar_device/zangar_device.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'onboarding_api.dart';
import 'onboarding_frame.dart';
import 'onboarding_text.dart';
import 'onboarding_fields.dart';
import 'onboarding_options.dart';
import 'onboarding_details.dart';
import 'onboarding_status.dart';
import 'onboarding_step.dart';
import '../realtime/live_reload.dart';
import 'support_message.dart';

export 'onboarding_step.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.api,
    required this.onSignOut,
    required this.cabinet,
  });

  final OnboardingApi api;
  final Future<void> Function() onSignOut;
  final WidgetBuilder cabinet;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow>
    with WidgetsBindingObserver, LiveReload<OnboardingFlow> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  OnboardingData? _application;
  OnboardingData? _setup;
  OnboardingStep? _step;
  bool _busy = false;
  bool _accepted = false;
  bool _inCabinet = false;
  String? _error;
  String? _logoUrl;
  String? _submitKey;
  (String, String)? _supportRetry;
  String _legalForm = 'LLP';
  String? _sector;
  String? _city;

  String text(String key) => onboardingText(context, key);
  OnboardingApi get api => widget.api;
  OnboardingData get application => _application ?? const {};
  OnboardingData? get policy => _setup?['policy'] as OnboardingData?;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.application, RealtimeTopics.membership};

  @override
  bool get liveBusy => _busy;

  /// The decision on the application appears by itself. Forms being filled in are never reloaded.
  @override
  Future<void> liveReload() async {
    final step = _step;
    if (_inCabinet) return;
    if (step == null) return _refresh();
    if (step.index < OnboardingStep.pending.index) return;
    final data = await api.load();
    if (step != OnboardingStep.active && onboardingStep(data) == OnboardingStep.active && data['id'] != null) _setup = await api.setup();
    if (!mounted || _busy || _step != step) return;
    _apply(data);
    if (data['status'] == 'ACTIVE' && data['id'] == null) setState(() => _inCabinet = true);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (_step == OnboardingStep.pending || _step == OnboardingStep.rejected)) {
      _refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on OnboardingException catch (e) {
      if (e.code == 'policy_required') {
        try {
          _setup = await api.setup();
        } on Exception {
          _setup = null;
        }
        if (mounted) {
          _apply(application, OnboardingStep.representative);
          setState(() => _accepted = false);
        }
      }
      if (mounted) setState(() => _error = e.code);
    } on Exception {
      if (mounted) setState(() => _error = 'offline');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() => _run(() async {
    final data = await api.load();
    final step = onboardingStep(data);
    if (step.index <= OnboardingStep.review.index ||
        step == OnboardingStep.active) {
      if (step != OnboardingStep.active || data['id'] != null) {
        _setup = await api.setup();
      }
    }
    if (!mounted) return;
    _apply(data);
    if (data['status'] == 'ACTIVE' && data['id'] == null) {
      setState(() => _inCabinet = true);
    }
    await _loadLogo();
  });

  Future<void> _loadLogo() async {
    if (application['hasLogo'] != true) return;
    try {
      final url = await api.logoUrl();
      if (mounted) setState(() => _logoUrl = url);
    } on Exception {
      if (mounted) setState(() => _logoUrl = null);
    }
  }

  void _apply(OnboardingData data, [OnboardingStep? next]) {
    if (!mounted) return;
    final step =
        next ??
        onboardingStep(data, policyVersion: policy?['version'] as String?);
    if (step != _step) _fill(data, step);
    setState(() {
      _application = data;
      _step = step;
      if (data['hasLogo'] != true) _logoUrl = null;
    });
  }

  void _fill(OnboardingData data, OnboardingStep step) {
    final section = data[step.name] as Map?;
    if (section != null) {
      for (final entry in section.entries) {
        if (entry.key is String && entry.value is String) {
          _controller(entry.key as String).text = entry.value as String;
        }
      }
    }
    if (step == OnboardingStep.representative) {
      _accepted =
          section != null && section['policyVersion'] == policy?['version'];
    }
    if (step == OnboardingStep.company) {
      _legalForm = section?['legalForm'] as String? ?? 'LLP';
      _sector = section?['sector'] as String?;
    }
    if (step == OnboardingStep.profile) _city = section?['city'] as String? ?? OnboardingOptions(_setup, 'ru').onlySlug('cities');
  }

  TextEditingController _controller(String key) =>
      _fields.putIfAbsent(key, TextEditingController.new);

  Map<String, String?> _values(List<String> keys) => {
    for (final key in keys)
      key: _controller(key).text.trim().isEmpty
          ? null
          : _controller(key).text.trim(),
  };

  void _save() {
    if (_form.currentState?.validate() != true) return;
    final step = _step!;
    final body = switch (step) {
      OnboardingStep.representative => {
        ..._values([
          'firstName',
          'lastName',
          'patronymic',
          'email',
          'position',
        ]),
        'policyVersion': policy?['version'] as String?,
      },
      OnboardingStep.company => {
        ..._values(['registrationNumber', 'officialName']),
        'legalForm': _legalForm,
        'sector': _sector,
      },
      OnboardingStep.profile => {
        ..._values([
          'tradeName',
          'description',
          'address',
          'phone',
          'whatsapp',
        ]),
        'city': _city,
      },
      _ => <String, String?>{},
    };
    final next = OnboardingStep.values[step.index + 1];
    _run(() async {
      _submitKey = null;
      _apply(await api.save(step.name, body), next);
    });
  }

  void _submit() => _run(() async {
    final key = _submitKey ??= OnboardingApi.requestId();
    _apply(await api.submit(key));
    _submitKey = null;
  });

  void _chooseLogo() => _run(() async {
    final image = await DevicePicker('logo').pickImage(source: ImageSource.gallery, requestFullMetadata: false);
    if (image == null) return;
    if (await image.length() > 5 * 1024 * 1024) {
      throw const OnboardingException('logo_too_large');
    }
    _apply(await api.uploadLogo(await image.readAsBytes()), _step);
    await _loadLogo();
  });

  void _editRejected() => _run(() async {
    _setup ??= await api.setup();
    final data = await api.edit();
    final stage = switch (data['correctionStage']) {
      'representative' => OnboardingStep.representative,
      'company' => OnboardingStep.company,
      _ => OnboardingStep.profile,
    };
    _apply(data, stage);
    await _loadLogo();
  });

  Future<void> _editSections() async {
    final step = await showModalBottomSheet<OnboardingStep>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final step in OnboardingStep.values.take(3))
              ListTile(
                title: Text(text(step.name)),
                onTap: () => Navigator.pop(context, step),
              ),
          ],
        ),
      ),
    );
    if (step != null && mounted) _apply(application, step);
  }

  Future<void> _openDocument(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'https' || !await launchUrl(uri)) {
      if (mounted) setState(() => _error = 'offline');
    }
  }

  Future<void> _support() async {
    final message = await askSupportMessage(context);
    if (message == null || message.length < 5 || !mounted) return;
    await _run(() async {
      final previous = _supportRetry;
      final key = previous != null && previous.$1 == message
          ? previous.$2
          : OnboardingApi.requestId();
      _supportRetry = (message, key);
      await api.contactSupport(key, message);
      _supportRetry = null;
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(text('supportSent'))));
      }
    });
  }

  /// Refs 04-06: the label sits above the field (with a red star when
  /// required); the input itself only carries the hint.
  @override
  Widget build(BuildContext context) {
    if (_inCabinet) return widget.cabinet(context);
    final step = _step;
    if (step == null) {
      return OnboardingFrame(
        title: text('pending'),
        children: [
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else ...[
            Text(text(_error ?? 'offline')),
            OnboardingButton(label: text('retry'), onPressed: _refresh),
            OnboardingButton(
              label: text('logout'),
              onPressed: widget.onSignOut,
              secondary: true,
            ),
          ],
        ],
      );
    }
    final isForm = step.index < OnboardingStep.review.index;
    final options = OnboardingOptions(
      _setup,
      Localizations.localeOf(context).languageCode,
    );
    final fields = OnboardingFields(context, options, _controller, _busy);
    final children = switch (step) {
      OnboardingStep.representative => fields.representative(
        policy: policy,
        accepted: _accepted,
        onConsent: (value) => setState(() => _accepted = value),
        refresh: _refresh,
      ),
      OnboardingStep.company => fields.company(
        legalForm: _legalForm,
        sector: _sector,
        onForm: (form) => setState(() => _legalForm = form),
        onSector: (v) => _sector = v,
      ),
      OnboardingStep.profile => fields.profile(
        logoUrl: _logoUrl,
        city: _city,
        onCity: (v) => _city = v,
        chooseLogo: _chooseLogo,
        deleteLogo: () => _run(() async {
          _apply(await api.deleteLogo(), _step);
        }),
      ),
      OnboardingStep.review => [
        OnboardingDetails(
          application: application,
          options: options,
          logoUrl: _logoUrl,
        ),
        onboardingNote(context, 'reviewNote'),
        OnboardingButton(
          label: text('submit'),
          onPressed: _busy ? null : _submit,
          icon: Icons.send_outlined,
        ),
        OnboardingButton(
          label: text('edit'),
          onPressed: _busy ? null : _editSections,
          secondary: true,
        ),
      ],
      OnboardingStep.pending => pendingApplication(
        context,
        application: application,
        busy: _busy,
        refresh: _refresh,
        signOut: widget.onSignOut,
      ),
      OnboardingStep.rejected => rejectedApplication(
        context,
        application: application,
        busy: _busy,
        edit: _editRejected,
        support: _support,
        signOut: widget.onSignOut,
      ),
      OnboardingStep.active => [
        const OnboardingArt('active'),
        OnboardingDetails(
          application: application,
          options: options,
          logoUrl: _logoUrl,
          summary: true,
        ),
        onboardingNote(context, 'activeNote'),
        OnboardingButton(
          label: text('cabinet'),
          onPressed: () => setState(() => _inCabinet = true),
          icon: Icons.arrow_forward,
          iconAtEnd: true,
        ),
      ],
    };
    return OnboardingFrame(
      key: ValueKey(step),
      compact: step != OnboardingStep.representative,
      title: text(step.name),
      subtitle: step == OnboardingStep.rejected
          ? null
          : text('${step.name}Hint'),
      onBack:
          !_busy && step.index > 0 && step.index <= OnboardingStep.review.index
          ? () => _apply(application, OnboardingStep.values[step.index - 1])
          : null,
      swallowBack: _busy && step.index > 0 && step.index <= OnboardingStep.review.index,
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              text(_error!),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (isForm)
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...children,
                OnboardingButton(
                  label: text('continue'),
                  onPressed:
                      _busy ||
                          (step == OnboardingStep.representative &&
                              (!_accepted || policy == null))
                      ? null
                      : _save,
                  icon: Icons.arrow_forward,
                  iconAtEnd: true,
                ),
                if (step == OnboardingStep.representative &&
                    policy != null &&
                    policy!['testOnly'] != true)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(text('policyPrefix')),
                        TextButton(
                          onPressed: () =>
                              _openDocument(policy!['termsUrl'] as String),
                          style: _legalLink,
                          child: Text(text('terms')),
                        ),
                        Text(text('and')),
                        TextButton(
                          onPressed: () =>
                              _openDocument(policy!['privacyUrl'] as String),
                          style: _legalLink,
                          child: Text(text('privacy')),
                        ),
                      ],
                    ),
                  ),
                if (step == OnboardingStep.company)
                  const OnboardingArt('active'),
                if (step == OnboardingStep.representative)
                  OnboardingButton(
                    label: text('logout'),
                    onPressed: _busy ? null : widget.onSignOut,
                    secondary: true,
                  ),
              ],
            ),
          )
        else
          ...children,
      ],
    );
  }
}

final _legalLink = TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 3), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap);
