import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/moderation_company_view.dart';
import '../ui/phone_queue.dart';
import '../ui/strings.dart';
import 'applications_api.dart';
import '../realtime/live.dart';

class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key, required this.api, this.queue = true});
  final ApplicationsApi api;

  /// On a phone the screen is the decision queue (Figma 127:251990); false keeps the paged list of every application.
  final bool queue;

  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  static const _pageSize = 50;
  int _page = 0;
  late Future<List<ApplicationData>> _list = widget.api.list(size: _pageSize);

  Future<void> _reload({int? page}) async {
    _page = page ?? _page;
    final future = widget.api.list(page: _page, size: _pageSize);
    setState(() { _list = future; });
    try {
      await future;
    } on Exception {
      // FutureBuilder displays the failed request.
    }
  }

  Future<void> _refreshLive() {
    final page = _page;
    return silently(() => widget.api.list(page: page, size: _pageSize), (items) {
      if (mounted && page == _page) setState(() { _list = SynchronousFuture(items); });
    });
  }

  @override
  Widget build(BuildContext context) => widget.queue && phoneQueue(context)
      ? CompanyModerationView(
          api: widget.api,
          tabs: const [],
          allList: (_) => ApplicationsScreen(api: widget.api, queue: false),
        )
      : RealtimeRefresh(topics: LiveTopics.applications, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder(
      future: _list,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(onPressed: _reload, child: Text(s['retry'])),
          );
        }
        final items = snapshot.data;
        if (items == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return RefreshIndicator(
          onRefresh: () => _reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (items.isEmpty) ListTile(title: Text(s['applicationEmpty'])),
              for (final item in items)
                ListTile(
                  title: Text(
                    (item['company'] as Map?)?['officialName']?.toString() ??
                        '',
                  ),
                  subtitle: Text(s['application${item['status']}']),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (context) => _ApplicationDetails(
                          api: widget.api,
                          id: item['id'] as String,
                        ),
                      ),
                    );
                    if (mounted) await _reload();
                  },
                ),
              if (_page > 0 || items.length == _pageSize)
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _page == 0
                          ? null
                          : () => _reload(page: _page - 1),
                      child: Text(s['applicationPrevious']),
                    ),
                    TextButton(
                      onPressed: items.length < _pageSize
                          ? null
                          : () => _reload(page: _page + 1),
                      child: Text(s['applicationNext']),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A partner application by id (opened from a tapped push).
class ApplicationDetailsScreen extends StatelessWidget {
  const ApplicationDetailsScreen({super.key, required this.api, required this.id});
  final ApplicationsApi api;
  final String id;

  @override
  Widget build(BuildContext context) => _ApplicationDetails(api: api, id: id);
}

class _ApplicationDetails extends StatefulWidget {
  const _ApplicationDetails({required this.api, required this.id});

  final ApplicationsApi api;
  final String id;

  @override
  State<_ApplicationDetails> createState() => _ApplicationDetailsState();
}

class _ApplicationDetailsState extends State<_ApplicationDetails> {
  late Future<(ApplicationData, List<ApplicationData>)> _details = _load();
  bool _busy = false;
  bool _authority = false;
  String? _logoUrl;

  Future<(ApplicationData, List<ApplicationData>)> _load() async {
    final application = await widget.api.get(widget.id);
    return (application, await widget.api.history(widget.id));
  }

  String _text(String key) => Strings.of(context)[key];

  Future<void> _decide(ApplicationData data, String action) async {
    String reason = '';
    List<String>? corrections;
    String stage = 'profile';
    if (action == 'REJECT') {
      final form = GlobalKey<FormState>();
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_text('applicationReject')),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: stage,
                    isExpanded: true,
                    items: [
                      for (final value in [
                        'representative',
                        'company',
                        'profile',
                      ])
                        DropdownMenuItem(
                          value: value,
                          child: Text(_text('applicationStage_$value')),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) stage = value;
                    },
                  ),
                  TextFormField(
                    maxLength: 500,
                    onSaved: (v) => reason = v!.trim(),
                    validator: (value) =>
                        value == null ||
                            value.trim().isEmpty ||
                            value.length > 500
                        ? _text('applicationReasonRequired')
                        : null,
                    decoration: InputDecoration(
                      labelText: _text('applicationReason'),
                    ),
                  ),
                  TextFormField(
                    maxLines: 4,
                    onSaved: (v) => corrections = _corrections(v),
                    validator: (value) {
                      final items = _corrections(value);
                      return items.isEmpty ||
                              items.length > 10 ||
                              items.any((item) => item.length > 240)
                          ? _text('applicationCorrectionsLimit')
                          : null;
                    },
                    decoration: InputDecoration(
                      labelText: _text('applicationCorrections'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_text('cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState?.validate() != true) return;
                form.currentState!.save();
                Navigator.pop(context, true);
              },
              child: Text(_text('applicationReject')),
            ),
          ],
        ),
      );
      if (accepted != true ||
          !mounted ||
          reason.isEmpty ||
          corrections == null) {
        return;
      }
    }
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.decide(
        widget.id,
        action: action,
        submissionId: data['submissionId'] as String,
        authorityVerified: _authority,
        reason: reason.isEmpty ? null : reason,
        correctionStage: action == 'REJECT' ? stage : null,
        corrections: corrections,
      );
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_text('applicationFailed'))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _details = _load();
          _busy = false;
          _authority = false;
        });
      }
    }
  }

  List<String> _corrections(String? value) => (value ?? '')
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  Future<void> _showLogo() async {
    try {
      final url = await widget.api.logo(widget.id);
      if (mounted) setState(() => _logoUrl = url);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_text('applicationFailed'))));
      }
    }
  }

  List<Widget> _fields(Map section, List<String> keys) => [
    for (final key in keys)
      if (section[key] != null)
        ListTile(
          dense: true,
          title: Text(_text('application_$key')),
          subtitle: SelectableText(switch (section[key]) {
            'LLP' => _text('application_LLP'),
            'SOLE_TRADER' => _text('application_SOLE_TRADER'),
            'home-services' => _text('application_home_services'),
            Object value => value.toString(),
            _ => '',
          }),
        ),
  ];

  Future<void> _refreshLive() => silently(_load, (details) {
    if (mounted && !_busy) setState(() { _details = SynchronousFuture(details); });
  });

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.applications, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_text('applicationTitle'))),
    body: FutureBuilder(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() { _details = _load(); }),
              child: Text(_text('retry')),
            ),
          );
        }
        final result = snapshot.data;
        if (result == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final (application, history) = result;
        final status = application['status'];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _text('application$status'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            ..._fields(application['company'] as Map? ?? const {}, [
              'legalForm',
              'registrationNumber',
              'officialName',
              'sector',
            ]),
            ..._fields(application['profile'] as Map? ?? const {}, [
              'tradeName',
              'description',
              'city',
              'address',
              'phone',
              'whatsapp',
            ]),
            ..._fields(application['representative'] as Map? ?? const {}, [
              'firstName',
              'lastName',
              'patronymic',
              'email',
              'position',
            ]),
            if (application['hasLogo'] == true)
              if (_logoUrl case final url?)
                Image.network(
                  url,
                  height: 110,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => TextButton(
                    onPressed: _showLogo,
                    child: Text(_text('retry')),
                  ),
                )
              else
                TextButton(
                  onPressed: _showLogo,
                  child: Text(_text('applicationLogo')),
                ),
            if (status == 'SUBMITTED' && AccessScope.can(context, Perm.partnersManage))
              FilledButton(
                onPressed: _busy ? null : () => _decide(application, 'START'),
                child: Text(_text('applicationStart')),
              ),
            if (status == 'UNDER_REVIEW' && AccessScope.can(context, Perm.partnersManage)) ...[
              CheckboxListTile(
                value: _authority,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _authority = value == true),
                title: Text(_text('applicationAuthority')),
              ),
              FilledButton(
                onPressed: _busy || !_authority
                    ? null
                    : () => _decide(application, 'APPROVE'),
                child: Text(_text('applicationApprove')),
              ),
              OutlinedButton(
                onPressed: _busy ? null : () => _decide(application, 'REJECT'),
                child: Text(_text('applicationReject')),
              ),
            ],
            const Divider(),
            Text(
              _text('applicationHistory'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final entry in history)
              ListTile(
                title: Text(_text('application${entry['status']}')),
                subtitle: Text(
                  [
                    entry['occurredAt'],
                    entry['actorSubject'],
                    entry['reason'],
                    entry['corrections'],
                  ].whereType<String>().join('\n'),
                ),
              ),
          ],
        );
      },
    ),
  );
}
