import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import 'applications_api.dart';

class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key, required this.api});
  final ApplicationsApi api;

  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  late Future<List<ApplicationData>> _list = widget.api.list();

  Future<void> _reload() async {
    final future = widget.api.list();
    setState(() => _list = future);
    try {
      await future;
    } on Exception {
      // FutureBuilder displays the failed request.
    }
  }

  @override
  Widget build(BuildContext context) {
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
          onRefresh: _reload,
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
            ],
          ),
        );
      },
    );
  }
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
    String corrections = '';
    String stage = 'profile';
    if (action == 'REJECT') {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_text('applicationReject')),
          content: SingleChildScrollView(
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
                TextField(
                  maxLength: 500,
                  onChanged: (v) => reason = v.trim(),
                  decoration: InputDecoration(
                    labelText: _text('applicationReason'),
                  ),
                ),
                TextField(
                  maxLines: 4,
                  onChanged: (v) => corrections = v.trim(),
                  decoration: InputDecoration(
                    labelText: _text('applicationCorrections'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_text('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_text('applicationReject')),
            ),
          ],
        ),
      );
      if (accepted != true ||
          !mounted ||
          reason.isEmpty ||
          corrections.isEmpty) {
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
        corrections: corrections.isEmpty
            ? null
            : corrections
                  .split('\n')
                  .map((v) => v.trim())
                  .where((v) => v.isNotEmpty)
                  .toList(),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_text('applicationTitle'))),
    body: FutureBuilder(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _details = _load()),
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
                  errorBuilder: (_, _, _) => Text(_text('applicationFailed')),
                )
              else
                TextButton(
                  onPressed: _showLogo,
                  child: Text(_text('applicationLogo')),
                ),
            if (status == 'SUBMITTED')
              FilledButton(
                onPressed: _busy ? null : () => _decide(application, 'START'),
                child: Text(_text('applicationStart')),
              ),
            if (status == 'UNDER_REVIEW') ...[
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
