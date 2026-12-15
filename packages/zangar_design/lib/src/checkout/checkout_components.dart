import 'dart:math' as math;

import 'package:flutter/services.dart' show MaxLengthEnforcement;

import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';
import '../service/service_components.dart';

/// Components of the Client order checkout (details, address, confirmation, success). Like the other Home components they hold no business
/// data: every text, price and image is passed in by the app. Sizes are reference pixels of the approved 887 px mock-ups ([ZHomeScale]);
/// colours come from [ZHomeColors], so the light theme follows the reference and the dark theme keeps the same structure.

const _gradientColors = [Color(0xFF4100DF), Color(0xFF692BFF)];

/// Back arrow and the title of a checkout step.
class ZCheckoutHeader extends StatelessWidget {
  const ZCheckoutHeader({
    super.key,
    required this.title,
    required this.backLabel,
    required this.onBack,
    this.centerTitle = false,
  });
  final String title;
  final String backLabel;
  final VoidCallback? onBack;

  /// Center the title between the back button and an equal spacer (confirmation-style headers).
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(14), u(14), u(37), u(8)),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: backLabel,
            child: InkWell(
              key: const Key('checkout-back'),
              customBorder: const CircleBorder(),
              onTap: onBack,
              child: SizedBox(
                width: u(96),
                height: u(96),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: u(54),
                  color: c.accent,
                ),
              ),
            ),
          ),
          SizedBox(width: u(6)),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: centerTitle ? TextAlign.center : TextAlign.start,
              style: zHomeText(
                size: u(42),
                weight: FontWeight.w800,
                color: c.ink,
                height: 1.15,
              ),
            ),
          ),
          if (centerTitle) SizedBox(width: u(96)),
        ],
      ),
    );
  }
}

/// Four-step progress line. Steps before [current] are done (outlined check), [current] is filled, the rest are faded.
class ZCheckoutStepper extends StatelessWidget {
  const ZCheckoutStepper({
    super.key,
    required this.labels,
    required this.current,
  });
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final n = labels.length;
    final dia = u(52);
    final large = zLargeText(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(37)),
      child: Semantics(
        label: '${current + 1}/$n ${labels[current]}',
        container: true,
        child: Column(
          children: [
            SizedBox(
              height: dia,
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth;
                  final cell = w / n;
                  final centers = [
                    for (var i = 0; i < n; i++) cell * i + cell / 2,
                  ];
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // line from the left edge to the first circle, between circles and out to the right edge
                      for (var i = -1; i < n; i++)
                        Positioned(
                          left: i < 0 ? 0 : centers[i],
                          width:
                              (i + 1 < n ? centers[i + 1] : w) -
                              (i < 0 ? 0 : centers[i]),
                          top: dia / 2 - u(1.5),
                          height: u(3),
                          child: ColoredBox(
                            color: (i + 1) <= current ? c.dotActive : c.dotIdle,
                          ),
                        ),
                      for (var i = 0; i < n; i++)
                        Positioned(
                          left: centers[i] - dia / 2,
                          top: 0,
                          child: _StepDot(
                            size: dia,
                            state: i < current ? 1 : (i == current ? 2 : 0),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            SizedBox(height: u(14)),
            Row(
              children: [
                for (var i = 0; i < n; i++)
                  Expanded(
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      maxLines: large ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(
                        size: u(24),
                        weight: i <= current
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: i <= current ? c.ink : c.hint,
                        height: 1.15,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.size, required this.state});
  final double size;

  /// 0 = ahead (faded), 1 = done (outlined), 2 = current (filled).
  final int state;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final filled = state == 2;
    final faded = state == 0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? c.dotActive : c.page,
        border: filled
            ? null
            : Border.all(color: faded ? c.dotIdle : c.dotActive, width: u(3.5)),
      ),
      child: Icon(
        Icons.check_rounded,
        size: u(30),
        color: filled ? Colors.white : (faded ? c.dotIdle : c.dotActive),
      ),
    );
  }
}

/// The chosen service: photo, title, price and rating.
class ZCheckoutServiceCard extends StatelessWidget {
  const ZCheckoutServiceCard({
    super.key,
    required this.title,
    required this.price,
    this.subtitle,
    this.rating,
    this.image,
  });
  final String title;

  /// One/two-line service summary under the title (confirmation screens); null hides it.
  final String? subtitle;

  /// Already formatted ("от 6 000 ₸"); null hides it.
  final String? price;
  final Widget? rating;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final large = zLargeText(context);
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      padding: EdgeInsets.all(u(15)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(30)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(20)),
            child: SizedBox(
              width: u(large ? 170 : 235),
              height: u(153),
              child: image ?? ColoredBox(color: c.tile),
            ),
          ),
          SizedBox(width: u(29)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  key: const Key('checkout-service-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: zHomeText(
                    size: u(29),
                    weight: FontWeight.w800,
                    color: c.ink,
                    height: 1.2,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  SizedBox(height: u(8)),
                  Text(
                    subtitle!,
                    key: const Key('checkout-service-subtitle'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: zHomeText(
                      size: u(26),
                      color: c.hint,
                      height: 1.25,
                    ),
                  ),
                ],
                if (price != null) ...[
                  SizedBox(height: u(8)),
                  Text(
                    price!,
                    key: const Key('checkout-service-price'),
                    style: zHomeText(
                      size: u(35),
                      weight: FontWeight.w800,
                      color: c.price,
                      height: 1.15,
                    ),
                  ),
                ],
                if (rating != null) ...[
                  SizedBox(height: u(8)),
                  rating!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Section caption ("Дата и время"); [hint] is the lighter suffix of "Фото (необязательно)".
class ZCheckoutSectionTitle extends StatelessWidget {
  const ZCheckoutSectionTitle(this.title, {super.key, this.hint});
  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(40), u(37), u(14)),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: title,
              style: zHomeText(
                size: u(33),
                weight: FontWeight.w800,
                color: c.ink,
                height: 1.2,
              ),
            ),
            if (hint != null)
              TextSpan(
                text: ' $hint',
                style: zHomeText(size: u(28), color: c.hint, height: 1.2),
              ),
          ],
        ),
      ),
    );
  }
}

/// A tappable field with a leading icon, a value and a chevron (date, time, address).
class ZPickerField extends StatelessWidget {
  const ZPickerField({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.placeholder = false,
    this.errorText,
    this.semanticsLabel,
  });
  final IconData icon;
  final String text;

  /// Shows [text] in the hint colour (nothing chosen yet).
  final bool placeholder;
  final VoidCallback? onTap;
  final String? errorText;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final error = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: semanticsLabel ?? text,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(u(26)),
              onTap: onTap,
              child: Ink(
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(u(26)),
                  border: Border.all(
                    color: error ? const Color(0xFFD92D20) : c.cardBorder,
                    width: error ? 1.6 : 1.2,
                  ),
                ),
                child: Container(
                  constraints: BoxConstraints(minHeight: u(89)),
                  padding: EdgeInsets.symmetric(
                    horizontal: u(26),
                    vertical: u(14),
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: u(46), color: c.icon),
                      SizedBox(width: u(20)),
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(28),
                            weight: FontWeight.w600,
                            color: placeholder ? c.hint : c.ink,
                            height: 1.2,
                          ),
                        ),
                      ),
                      SizedBox(width: u(10)),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: u(46),
                        color: c.ink,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (error)
          Padding(
            padding: EdgeInsets.only(top: u(8), left: u(8)),
            child: Text(
              errorText!,
              style: zHomeText(
                size: u(23),
                weight: FontWeight.w600,
                color: const Color(0xFFD92D20),
                height: 1.2,
              ),
            ),
          ),
      ],
    );
  }
}

/// Multi-line text field with a live "n / max" counter.
class ZCheckoutTextArea extends StatelessWidget {
  const ZCheckoutTextArea({
    super.key,
    required this.controller,
    required this.maxLength,
    required this.hint,
    this.errorText,
    this.onChanged,
    this.focusNode,
    this.minLines = 3,
  });
  final TextEditingController controller;
  final int maxLength;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final error = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(u(30), u(22), u(30), u(16)),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(
              color: error ? const Color(0xFFD92D20) : c.cardBorder,
              width: error ? 1.6 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('checkout-description'),
                controller: controller,
                focusNode: focusNode,
                minLines: minLines,
                maxLines: 6,
                maxLength: maxLength,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                onChanged: onChanged,
                style: zHomeText(size: u(28), color: c.ink, height: 1.3),
                cursorColor: c.accent,
                decoration: InputDecoration(
                  isCollapsed: true,
                  // All states borderless: the card around the field is the border (reference). The theme's
                  // outline otherwise shows through as an inner box.
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  counterText: '',
                  hintText: hint,
                  hintStyle: zHomeText(
                    size: u(28),
                    color: c.hint.withValues(alpha: 0.7),
                    height: 1.3,
                  ),
                ),
              ),
              SizedBox(height: u(10)),
              Align(
                alignment: Alignment.centerRight,
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (_, v, _) => Text(
                    '${v.text.characters.length} / $maxLength',
                    key: const Key('checkout-counter'),
                    style: zHomeText(size: u(24), color: c.hint, height: 1.2),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (error)
          Padding(
            padding: EdgeInsets.only(top: u(8), left: u(8)),
            child: Text(
              errorText!,
              style: zHomeText(
                size: u(23),
                weight: FontWeight.w600,
                color: const Color(0xFFD92D20),
                height: 1.2,
              ),
            ),
          ),
      ],
    );
  }
}

/// Side of a photo tile in reference pixels (four fit in a row).
const double _photoTile = 186;

/// A picked photo: preview, a remove button, and the upload state (progress, failure with retry).
/// [tileWidth]/[tileHeight] are in reference pixels: the checkout reference shows landscape tiles
/// (210x150, measured on ref 04) while the review reference keeps square ones (the default).
class ZPhotoTile extends StatelessWidget {
  const ZPhotoTile({
    super.key,
    required this.image,
    required this.onRemove,
    required this.removeLabel,
    this.uploading = false,
    this.failed = false,
    this.onRetry,
    this.retryLabel = '',
    this.tileWidth = _photoTile,
    this.tileHeight = _photoTile,
  });
  final Widget image;
  final VoidCallback? onRemove;
  final String removeLabel;
  final bool uploading;
  final bool failed;
  final VoidCallback? onRetry;
  final String retryLabel;
  final double tileWidth;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return SizedBox(
      width: u(tileWidth),
      height: u(tileHeight),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(24)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            if (uploading)
              ColoredBox(
                color: Colors.black38,
                child: Center(
                  child: SizedBox(
                    width: u(48),
                    height: u(48),
                    child: const CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (failed)
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: retryLabel,
                  child: InkWell(
                    key: const Key('photo-retry'),
                    onTap: onRetry,
                    child: ColoredBox(
                      color: Colors.black54,
                      child: Center(
                        child: Icon(
                          Icons.refresh_rounded,
                          size: u(56),
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: u(8),
              right: u(8),
              child: Semantics(
                button: true,
                label: removeLabel,
                child: InkWell(
                  key: const Key('photo-remove'),
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: Container(
                    width: u(46),
                    height: u(46),
                    decoration: BoxDecoration(
                      color: c.card,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, size: u(30), color: c.ink),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dashed "add photo" tile. [tileWidth]/[tileHeight] mirror [ZPhotoTile] (reference pixels).
class ZAddPhotoTile extends StatelessWidget {
  const ZAddPhotoTile({super.key, required this.label, required this.onTap, this.tileWidth = _photoTile, this.tileHeight = _photoTile});
  final String label;
  final VoidCallback? onTap;
  final double tileWidth;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return SizedBox(
      width: u(tileWidth),
      height: u(tileHeight),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        child: CustomPaint(
          painter: _DashedRRect(
            color: c.dotIdle,
            radius: u(24),
            stroke: u(2.4),
          ),
          child: InkWell(
            key: const Key('add-photo'),
            borderRadius: BorderRadius.circular(u(24)),
            onTap: onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: u(tileWidth - 16)),
                  child: Padding(
                    padding: EdgeInsets.all(u(8)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: u(62),
                          color: onTap == null ? c.dotIdle : c.accent,
                        ),
                        SizedBox(height: u(4)),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w600,
                            color: onTap == null ? c.hint : c.ink,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect({
    required this.color,
    required this.radius,
    required this.stroke,
  });
  final Color color;
  final double radius, stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const dash = 9.0, gap = 7.0;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) =>
      old.color != color || old.radius != radius || old.stroke != stroke;
}

/// One row of a switch card: icon, title, subtitle and a brand switch.
class ZSwitchRow extends StatelessWidget {
  const ZSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        label: title,
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(22)),
            child: Row(
              children: [
                SizedBox(
                  width: u(60),
                  child: Icon(icon, size: u(52), color: c.icon),
                ),
                SizedBox(width: u(24)),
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
                      SizedBox(height: u(4)),
                      Text(
                        subtitle,
                        style: zHomeText(
                          size: u(24),
                          color: c.hint,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: u(16)),
                ZBrandSwitch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand toggle: violet track when on, a soft lilac track when off, white thumb.
class ZBrandSwitch extends StatelessWidget {
  const ZBrandSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: u(83),
        height: u(50),
        padding: EdgeInsets.all(u(5)),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(u(25)),
          color: value ? c.dotActive : c.dotIdle,
        ),
        child: Container(
          width: u(40),
          height: u(40),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded card that holds rows separated by inset dividers.
class ZCheckoutCard extends StatelessWidget {
  const ZCheckoutCard({super.key, required this.children, this.soft = false});
  final List<Widget> children;

  /// Filled soft background without a border (the address comment block).
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      decoration: BoxDecoration(
        color: soft ? c.tile : c.card,
        borderRadius: BorderRadius.circular(u(30)),
        border: soft ? null : Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(30)),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(28)),
                  child: Divider(height: 1, thickness: 1, color: c.cardBorder),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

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
                border: InputBorder.none,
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
                    border: InputBorder.none,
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

/// The frame of the address map: rounded corners, the locate button on top. The map itself is passed in (it needs a platform plugin).
class ZMapFrame extends StatelessWidget {
  const ZMapFrame({
    super.key,
    required this.map,
    required this.onLocate,
    required this.locateLabel,
    this.locating = false,
    this.overlay,
    this.heightUnits = 346,
  });
  final Widget map;
  final VoidCallback? onLocate;
  final String locateLabel;
  final bool locating;
  final Widget? overlay;

  /// Frame height in reference pixels (the checkout address map is 346; the saved-address
  /// form map of ref 33 is taller).
  final double heightUnits;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      height: u(heightUnits),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(u(36)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(35)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            map,
            ?overlay,
            Positioned(
              right: u(18),
              bottom: u(18),
              child: Semantics(
                button: true,
                label: locateLabel,
                child: Material(
                  color: c.card,
                  elevation: 3,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('locate-me'),
                    customBorder: const CircleBorder(),
                    onTap: locating ? null : onLocate,
                    child: SizedBox(
                      width: u(92),
                      height: u(92),
                      child: locating
                          ? Padding(
                              padding: EdgeInsets.all(u(26)),
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: c.accent,
                              ),
                            )
                          : Icon(
                              Icons.my_location_rounded,
                              size: u(50),
                              color: c.ink,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The marker drawn at the centre of the map: a violet pin (the map moves under it).
class ZMapPin extends StatelessWidget {
  const ZMapPin({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final s = u(size);
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(painter: _PinPainter()),
    );
  }
}

class _PinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = w * 0.42;
    final cx = w / 2, cy = r;
    final path = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r))
      ..moveTo(cx - r * 0.78, cy + r * 0.62)
      ..quadraticBezierTo(cx, h * 1.05, cx + r * 0.78, cy + r * 0.62)
      ..close();
    canvas.drawShadow(path, Colors.black54, 3, false);
    canvas.drawPath(path, Paint()..color = const Color(0xFF3809E4));
    canvas.drawCircle(Offset(cx, cy), r * 0.38, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PinPainter old) => false;
}

/// Pinned bottom bar for a checkout step: the brand gradient button (same look as the service order button).
class ZCheckoutBar extends StatelessWidget {
  const ZCheckoutBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.secondary,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// Optional text button under the main one (for example "edit").
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final enabled = onPressed != null && !busy;
    return Container(
      decoration: BoxDecoration(
        color: c.page,
        border: Border(top: BorderSide(color: c.cardBorder, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(u(26), u(26), u(26), u(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                enabled: enabled,
                label: label,
                child: Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: enabled
                            ? _gradientColors
                            : [c.dotIdle, c.dotIdle],
                      ),
                      borderRadius: BorderRadius.circular(u(48)),
                    ),
                    child: InkWell(
                      key: const Key('checkout-next'),
                      borderRadius: BorderRadius.circular(u(48)),
                      onTap: enabled ? onPressed : null,
                      child: Container(
                        constraints: BoxConstraints(minHeight: u(92)),
                        padding: EdgeInsets.symmetric(
                          horizontal: u(24),
                          vertical: u(14),
                        ),
                        alignment: Alignment.center,
                        child: busy
                            ? SizedBox(
                                width: u(44),
                                height: u(44),
                                child: const CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                label,
                                textAlign: TextAlign.center,
                                style: zHomeText(
                                  size: u(34),
                                  weight: FontWeight.w800,
                                  color: enabled ? Colors.white : c.hint,
                                  height: 1.2,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              ?secondary,
            ],
          ),
        ),
      ),
    );
  }
}

/// A soft secondary button ("На главную").
class ZSoftButton extends StatelessWidget {
  const ZSoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
  });
  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(u(48)),
        child: InkWell(
          key: buttonKey,
          borderRadius: BorderRadius.circular(u(48)),
          onTap: onPressed,
          child: Container(
            constraints: BoxConstraints(minHeight: u(92)),
            padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(14)),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: zHomeText(
                size: u(32),
                weight: FontWeight.w800,
                color: c.ink,
                height: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of the confirmation summary: icon, small caption, value and an optional "change" action.
class ZSummaryRow extends StatelessWidget {
  const ZSummaryRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onChange,
    this.changeLabel = '',
    this.valueColor,
    this.extra,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onChange;
  final String changeLabel;
  final Color? valueColor;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(22)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: u(56),
            child: Icon(icon, size: u(46), color: c.icon),
          ),
          SizedBox(width: u(22)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: zHomeText(size: u(23), color: c.hint, height: 1.2),
                ),
                SizedBox(height: u(4)),
                Text(
                  value,
                  style: zHomeText(
                    size: u(28),
                    weight: FontWeight.w700,
                    color: valueColor ?? c.ink,
                    height: 1.3,
                  ),
                ),
                if (extra != null) ...[SizedBox(height: u(12)), extra!],
              ],
            ),
          ),
          if (onChange != null)
            Semantics(
              button: true,
              label: '$changeLabel: $label',
              child: InkWell(
                onTap: onChange,
                borderRadius: BorderRadius.circular(u(16)),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: u(10),
                    vertical: u(8),
                  ),
                  child: Text(
                    changeLabel,
                    style: zHomeText(
                      size: u(25),
                      weight: FontWeight.w700,
                      color: c.accent,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The success illustration: a violet rounded badge with a white check and bright sparks around it.
class ZSuccessBadge extends StatelessWidget {
  const ZSuccessBadge({super.key, this.size = 380});
  final double size;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    return ExcludeSemantics(
      child: SizedBox(
        width: u(size),
        height: u(size * 0.82),
        child: CustomPaint(painter: _BadgePainter()),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height * 0.52;
    final side = size.height * 0.62;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: side, height: side),
      Radius.circular(side * 0.3),
    );
    // soft ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy + side * 0.62),
        width: side * 0.9,
        height: side * 0.12,
      ),
      Paint()
        ..color = const Color(0x22443AA0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(
      rect.shift(Offset(0, side * 0.05)),
      Paint()
        ..color = const Color(0x553809E4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9B6CFF), Color(0xFF5B2BE8), Color(0xFF3F14D6)],
        ).createShader(rect.outerRect),
    );
    canvas.drawRRect(
      rect.deflate(side * 0.015),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * 0.02
        ..color = Colors.white24,
    );
    final check = Path()
      ..moveTo(cx - side * 0.2, cy + side * 0.0)
      ..lineTo(cx - side * 0.05, cy + side * 0.15)
      ..lineTo(cx + side * 0.22, cy - side * 0.14);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = side * 0.115
        ..color = Colors.white,
    );
    final spark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = side * 0.05;
    void dash(double angle, double r1, double r2, Color color) {
      final a = angle * math.pi / 180;
      canvas.drawLine(
        Offset(cx + math.cos(a) * r1, cy + math.sin(a) * r1),
        Offset(cx + math.cos(a) * r2, cy + math.sin(a) * r2),
        spark..color = color,
      );
    }

    const amber = Color(0xFFFFB400), violet = Color(0xFF5B3CE8);
    dash(-150, side * 0.72, side * 0.88, amber);
    dash(-118, side * 0.74, side * 0.9, violet);
    dash(-52, side * 0.74, side * 0.9, amber);
    dash(-24, side * 0.76, side * 0.92, violet);
    dash(14, side * 0.74, side * 0.9, violet);
    dash(168, side * 0.74, side * 0.9, amber);
    dash(52, side * 0.76, side * 0.9, amber);
  }

  @override
  bool shouldRepaint(_BadgePainter old) => false;
}

/// One stage of the "what next" list.
class ZNextStep {
  const ZNextStep({
    required this.title,
    required this.subtitle,
    required this.done,
  });
  final String title;
  final String subtitle;
  final bool done;
}

/// "Что дальше?" block: heading with an info icon and a white card with a vertical stepper.
class ZNextSteps extends StatelessWidget {
  const ZNextSteps({super.key, required this.title, required this.steps});
  final String title;
  final List<ZNextStep> steps;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(30)),
      padding: EdgeInsets.fromLTRB(u(14), u(22), u(14), u(14)),
      decoration: BoxDecoration(
        color: c.tile,
        borderRadius: BorderRadius.circular(u(34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: u(22), bottom: u(18)),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: u(52), color: c.icon),
                SizedBox(width: u(20)),
                Expanded(
                  child: Text(
                    title,
                    style: zHomeText(
                      size: u(31),
                      weight: FontWeight.w800,
                      color: c.ink,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(14)),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(u(26)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < steps.length; i++)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: u(52),
                          child: Column(
                            children: [
                              Container(
                                width: u(50),
                                height: u(50),
                                margin: EdgeInsets.only(top: u(6)),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: steps[i].done ? c.dotActive : c.card,
                                  border: steps[i].done
                                      ? null
                                      : Border.all(
                                          color: c.dotIdle,
                                          width: u(3),
                                        ),
                                ),
                                child: steps[i].done
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: u(32),
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              if (i < steps.length - 1)
                                Expanded(
                                  child: Container(
                                    width: u(3),
                                    color: c.dotIdle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(width: u(30)),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: u(2),
                              bottom: i < steps.length - 1 ? u(22) : u(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  steps[i].title,
                                  style: zHomeText(
                                    size: u(29),
                                    weight: FontWeight.w800,
                                    color: c.ink,
                                    height: 1.2,
                                  ),
                                ),
                                SizedBox(height: u(2)),
                                Text(
                                  steps[i].subtitle,
                                  style: zHomeText(
                                    size: u(24),
                                    color: c.hint,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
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

/// The created order on the success screen: photo, title, price, date/time and address.
class ZOrderResultCard extends StatelessWidget {
  const ZOrderResultCard({
    super.key,
    required this.title,
    required this.price,
    required this.when,
    required this.address,
    this.image,
  });
  final String title;
  final String? price;
  final String when;
  final String address;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final large = zLargeText(context);
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(
              size: u(29),
              weight: FontWeight.w800,
              color: c.ink,
              height: 1.2,
            ),
          ),
        ),
        if (price != null && !large) ...[
          SizedBox(width: u(10)),
          Text(
            price!,
            style: zHomeText(
              size: u(33),
              weight: FontWeight.w800,
              color: c.price,
              height: 1.2,
            ),
          ),
        ],
      ],
    );
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(30)),
      padding: EdgeInsets.all(u(20)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(30)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(20)),
            child: SizedBox(
              width: u(large ? 130 : 180),
              height: u(153),
              child: image ?? ColoredBox(color: c.tile),
            ),
          ),
          SizedBox(width: u(26)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                head,
                if (price != null && large) ...[
                  SizedBox(height: u(4)),
                  Text(
                    price!,
                    style: zHomeText(
                      size: u(33),
                      weight: FontWeight.w800,
                      color: c.price,
                      height: 1.2,
                    ),
                  ),
                ],
                SizedBox(height: u(12)),
                _line(context, Icons.calendar_today_outlined, when),
                SizedBox(height: u(8)),
                _line(context, Icons.location_on_outlined, address),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: u(36), color: c.icon),
        SizedBox(width: u(12)),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(size: u(24), color: c.ink, height: 1.25),
          ),
        ),
      ],
    );
  }
}
