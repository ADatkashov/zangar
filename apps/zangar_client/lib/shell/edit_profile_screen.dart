import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_api.dart' show formatPhone;
import '../account/account_widgets.dart';
import '../account/avatar_sheet.dart';
import '../ui/strings.dart';
import '../ui/unsaved_guard.dart';
import 'user_profile.dart';

/// Edit profile (V3.1 127:104294, photo updated 127:104610): photo, name, surname and the verified phone. Language,
/// security, addresses and payments are on the profile and in settings.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final _name = TextEditingController(text: widget.profile.displayName ?? '');
  late final _surname = TextEditingController(text: widget.profile.surname ?? '');
  bool _busy = false;
  bool _failed = false;
  bool _photoUpdated = false;
  // What the fields were last filled with: only an untouched field follows a later answer.
  String _shownName = '', _shownSurname = '';

  void _fill() {
    final name = widget.profile.displayName ?? '', surname = widget.profile.surname ?? '';
    if (name != _shownName && _name.text == _shownName) _name.text = name;
    if (surname != _shownSurname && _surname.text == _shownSurname) _surname.text = surname;
    _shownName = name;
    _shownSurname = surname;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _shownName = _name.text;
    _shownSurname = _surname.text;
    widget.profile.addListener(_fill);
    // A profile that failed to load at start (offline) is asked for again; after this frame, as it notifies.
    if (!widget.profile.loaded) unawaited(Future.microtask(widget.profile.load));
  }

  @override
  void dispose() {
    widget.profile.removeListener(_fill);
    _name.dispose();
    _surname.dispose();
    super.dispose();
  }

  /// The initials follow the fields being edited (and falls back to the saved name).
  String get _draftName {
    final typed = '${_name.text.trim()} ${_surname.text.trim()}'.trim();
    return typed.isNotEmpty ? typed : (widget.profile.fullName ?? '');
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await widget.profile.save(_name.text, surname: _surname.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  Future<void> _pickPhoto() async {
    final updated = await showAvatarSheet(context, widget.profile);
    if (mounted && updated) setState(() => _photoUpdated = true);
  }

  Widget _label(ZV31 z, String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      );

  Widget _field(ZV31 z, Key key, String label, TextEditingController controller) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _label(z, label),
        TextField(
          key: key,
          controller: controller,
          maxLength: UserProfile.maxLength,
          onChanged: (_) => setState(() {}),
          style: ZV31Text.subtitle.copyWith(color: z.ink),
          decoration: const InputDecoration(counterText: ''),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return UnsavedChangesGuard(
      listenable: Listenable.merge([_name, _surname]),
      dirty: () => !_busy && (_name.text != (widget.profile.displayName ?? '') || _surname.text != (widget.profile.surname ?? '')),
      child: AccountPage(
        listKey: const Key('edit-profile'),
        title: s['profileEditTitle'],
        backLabel: s['detailsBack'],
        footer: FilledButton(key: const Key('profile-save-changes'), onPressed: _busy ? null : _save, child: Text(s['profileSaveChanges'])),
        children: [
          AccountTheme(builder: (context) {
            final z = ZV31.of(context);
            final phone = widget.profile.phone;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: EditablePhoto(profile: widget.profile, name: _draftName, size: 56, onPick: _pickPhoto)),
              const SizedBox(height: 12),
              Center(child: TextButton(key: const Key('edit-profile-change-photo'), onPressed: _pickPhoto, child: Text(_photoUpdated ? s['accPhotoUpdated'] : s['accPhotoChange']))),
              _field(z, const Key('profile-name'), s['accFirstName'], _name),
              _field(z, const Key('profile-surname'), s['profileSurnameLabel'], _surname),
              if (phone != null) ...[
                _label(z, s['accPhone']),
                Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: z.disabledBg, borderRadius: BorderRadius.circular(z.radiusControl)),
                  child: Text(formatPhone(phone), key: const Key('edit-profile-phone'), style: ZV31Text.subtitle.copyWith(color: z.inkMuted)),
                ),
                const SizedBox(height: 8),
                Text(s['accPhoneVerified'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ],
              if (_failed) ...[
                const SizedBox(height: 12),
                Text(s['profileNameFailed'], key: const Key('profile-name-failed'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
              ],
            ]);
          }),
        ],
      ),
    );
  }
}
