part of 'service_editor_screen.dart';

/// The field, choice and switch rows of the editor.
extension _ServiceEditorFields on _ServiceEditorScreenState {
  Widget _title2(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: (phoneQueue(context) ? ZV31Text.title : ZV31Text.subtitle).copyWith(color: _z.ink)),
  );

  Widget _text(
    String key,
    TextEditingController c,
    String label, {
    int? max,
    int minLines = 1,
    int lines = 1,
    String? error,
    String? helper,
    bool digits = false,
  }) => V31Labelled(
    label,
    child: TextField(
      key: Key(key),
      controller: c,
      enabled: _editable && !_busy,
      maxLength: max,
      minLines: minLines,
      maxLines: lines,
      style: ZV31Text.bodyStrong.copyWith(color: _z.ink),
      keyboardType: digits ? TextInputType.number : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      onChanged: (_) => _mark(),
      decoration: InputDecoration(errorText: error, errorMaxLines: 2, helperText: helper, helperMaxLines: 2, counterText: ''),
    ),
  );

  String? _req(TextEditingController c, Loc l) => _submitted && c.text.trim().isEmpty ? l['seRequired'] : null;

  Widget _dropdown<T>(String key, String label, T? value, Map<T, String> items, ValueChanged<T?> onChanged, {String? error}) => V31Labelled(
    label,
    child: DropdownButtonFormField<T>(
      key: Key(key),
      initialValue: items.containsKey(value) ? value : null,
      isExpanded: true,
      style: ZV31Text.bodyStrong.copyWith(color: _z.ink),
      decoration: InputDecoration(errorText: error),
      items: [
        for (final e in items.entries)
          DropdownMenuItem<T>(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _editable && !_busy
          ? (v) {
              onChanged(v);
              _mark();
            }
          : null,
    ),
  );

  Widget _switch(String key, String label, bool value, ValueChanged<bool> onChanged) => KeyedSubtree(
    key: Key(key),
    child: V31Toggle(
      label: label,
      value: value,
      onChanged: _editable && !_busy
          ? (v) {
              onChanged(v);
              _mark();
            }
          : null,
    ),
  );

  /// A card on wider screens; the phone frame draws the fields straight on the page.
  Widget _section({Key? key, required Widget child}) => phoneQueue(context) ? KeyedSubtree(key: key, child: child) : PCard(key: key, child: child);
}
