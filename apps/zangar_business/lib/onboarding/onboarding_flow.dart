import 'package:zangar_device/zangar_device.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:url_launcher/url_launcher.dart';

import 'company_open_failed.dart';
import 'onboarding_api.dart';
import 'onboarding_frame.dart';
import 'onboarding_text.dart';
import 'onboarding_fields.dart';
import 'onboarding_options.dart';
import 'onboarding_details.dart';
import 'onboarding_status.dart';
import 'onboarding_step.dart';
import '../realtime/live_reload.dart';
import '../ui/v31_work_theme.dart';
import 'support_message.dart';
import 'sign_out_confirm.dart';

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

  Future<void> _editCompany(BuildContext themed) async {
    final step = await askCompanySection(themed);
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

  @override
  Widget build(BuildContext context) {
    if (_inCabinet) return widget.cabinet(context);
    // The fields and sheets need a context under the V3.1 theme.
    return V31WorkTheme(child: Builder(builder: _page));
  }

  Widget _page(BuildContext context) {
    final step = _step;
    if (step == null) {
      if (_busy) {
        return OnboardingFrame(title: null, children: [ZV31Skeleton(label: text('loading'))]);
      }
      return CompanyOpenFailed(error: _error ?? 'offline', onRetry: _refresh, onSignOut: widget.onSignOut);
    }
    return switch (step) {
      OnboardingStep.pending => PendingApplication(
        application: application,
        busy: _busy,
        error: _error,
        refresh: _refresh,
        signOut: widget.onSignOut,
      ),
      OnboardingStep.rejected => RejectedApplication(
        application: application,
        busy: _busy,
        error: _error,
        edit: _editRejected,
        support: _support,
        signOut: widget.onSignOut,
      ),
      OnboardingStep.active => ActiveApplication(
        busy: _busy,
        error: _error,
        open: () => setState(() => _inCabinet = true),
      ),
      _ => _registration(context, step),
    };
  }

  /// One of the four registration steps (127:140491 … 127:140543).
  Widget _registration(BuildContext context, OnboardingStep step) {
    final options = OnboardingOptions(_setup, Localizations.localeOf(context).languageCode);
    final gap = step.index < OnboardingStep.profile.index ? 12.0 : 8.0;
    final fields = OnboardingFields(context, options, _controller, _busy, gap: gap);
    final children = switch (step) {
      OnboardingStep.representative => fields.representative(),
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
      _ => [
        OnboardingDetails(
          application: application,
          options: options,
          logoUrl: _logoUrl,
          onEditCompany: _busy ? null : () => _editCompany(context),
          onEditRepresentative: _busy ? null : () => _apply(application, OnboardingStep.representative),
        ),
      ],
    };
    final review = step == OnboardingStep.review;
    final first = step == OnboardingStep.representative;
    return OnboardingFrame(
      key: ValueKey(step),
      header: text('registration'),
      stage: step.index + 1,
      stageCaption: text('step').replaceAll('{n}', '${step.index + 1}'),
      gap: gap,
      title: text(step.name),
      subtitle: text('${step.name}Hint'),
      busy: _busy,
      onBack: !_busy && !first ? () => _apply(application, OnboardingStep.values[step.index - 1]) : null,
      swallowBack: _busy && !first,
      // The first step has no previous one: its arrow signs out, back to the sign-in screen.
      leadingLabel: first ? text('logout') : null,
      onLeading: first && !_busy ? () => confirmSignOut(context, widget.onSignOut) : null,
      footer: RegistrationFooter(
        error: _error == null ? null : text(_error!),
        consent: [
          if (first)
            ...fields.consent(
              policy: policy,
              accepted: _accepted,
              onConsent: (value) => setState(() => _accepted = value),
              refresh: _refresh,
              openDocument: _openDocument,
            ),
        ],
        label: text(review ? 'submit' : 'continue'),
        blocked: _busy || (first && (!_accepted || policy == null)),
        onNext: review ? _submit : _save,
      ),
      // The column is keyed by step: the form's global key would otherwise carry field state to the next one.
      children: review
          ? children
          : [Form(key: _form, child: Column(key: ValueKey(step), crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
    );
  }
}
