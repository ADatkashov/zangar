import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// A small editable field with a leading icon (entrance / floor / apartment).
class ZMiniField extends StatelessWidget {
  const ZMiniField({
    super.key,
    required this.icon,
    required this.controller,
    required this.label,
    this.keyboardType = TextInputType.text,
    this.onChanged,
    this.maxLength = 20,
  });
  final IconData icon;
  final TextEditingController controller;
  final String label;
  final TextInputType keyboardType;
  final ValueChanged<String>? onChanged;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      constraints: BoxConstraints(minHeight: u(100)),
      padding: EdgeInsets.symmetric(horizontal: u(22)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(26)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Row(
        children: [
          Icon(icon, size: u(44), color: c.icon),
          SizedBox(width: u(14)),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              maxLength: maxLength,
              onChanged: onChanged,
              style: zHomeText(
                size: u(32),
                weight: FontWeight.w700,
                color: c.ink,
                height: 1.2,
              ),
              cursorColor: c.accent,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
                hintText: label,
                hintStyle: zHomeText(
                  size: u(24),
                  weight: FontWeight.w500,
                  color: c.hint.withValues(alpha: 0.8),
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft block with an icon, a title and an editable multi-line text (address comment).
class ZCommentField extends StatelessWidget {
  const ZCommentField({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.controller,
    this.onChanged,
    this.maxLength = 300,
  });
  final IconData icon;
  final String title;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      padding: EdgeInsets.fromLTRB(u(26), u(22), u(26), u(18)),
      decoration: BoxDecoration(
        color: c.tile,
        borderRadius: BorderRadius.circular(u(30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: u(4)),
            child: Icon(icon, size: u(46), color: c.icon),
          ),
          SizedBox(width: u(20)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: zHomeText(
                    size: u(28),
                    weight: FontWeight.w800,
                    color: c.ink,
                    height: 1.2,
                  ),
                ),
                SizedBox(height: u(6)),
                TextField(
                  key: const Key('address-comment'),
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: maxLength,
                  onChanged: onChanged,
                  textCapitalization: TextCapitalization.sentences,
                  style: zHomeText(size: u(28), color: c.ink, height: 1.3),
                  cursorColor: c.accent,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                    hintText: hint,
                    hintStyle: zHomeText(
                      size: u(28),
                      color: c.hint.withValues(alpha: 0.7),
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
