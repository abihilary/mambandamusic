import 'package:flutter/material.dart';
import '../core/theme.dart';

void toast(BuildContext c, String msg, {bool bad = false}) {
  final m = ScaffoldMessenger.of(c);
  m.hideCurrentSnackBar();
  m.showSnackBar(notification(msg, bad: bad));
}

SnackBar notification(String msg, {bool bad = false}) => SnackBar(
    content: Text(msg,
        style: TextStyle(
            color: bad ? C.bad : C.text, fontWeight: FontWeight.w600)),
    backgroundColor: C.s3,
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: C.line)),
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
  );

class AnimatedTap extends StatefulWidget {
  const AnimatedTap(
      {super.key,
      required this.child,
      required this.onTap,
      this.pressedScale = .975});
  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;

  @override
  State<AnimatedTap> createState() => _AnimatedTapState();
}

class _AnimatedTapState extends State<AnimatedTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: widget.child,
        ),
      );
}

class Panel extends StatefulWidget {
  const Panel(
      {super.key,
      required this.child,
      this.pad = 16,
      this.onTap,
      this.color = C.s1,
      this.border = Colors.transparent,
      this.margin});
  final Widget child;
  final double pad;
  final VoidCallback? onTap;
  final Color color, border;
  final EdgeInsets? margin;
  @override
  State<Panel> createState() => _PanelState();
}

class _PanelState extends State<Panel> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: widget.onTap != null && _pressed ? .985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          margin: widget.margin,
          decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: widget.border)),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: widget.onTap,
              onHighlightChanged: widget.onTap == null
                  ? null
                  : (value) => setState(() => _pressed = value),
              child: Padding(
                  padding: EdgeInsets.all(widget.pad), child: widget.child),
            ),
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = C.mute, this.filled = false});
  final String text;
  final Color color;
  final bool filled;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: filled ? color : color.withAlpha(30),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: filled ? color : color.withAlpha(90)),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: filled ? C.limeInk : color)),
      );
}

Color statusColor(String s) => switch (s) {
      'Live' || 'Running' || 'Valid' || 'Verified' => C.lime,
      'In review' || 'Submitted' || 'Scheduled' || 'Paused' => C.warn,
      'Draft' || 'Ended' => C.dim,
      _ => C.mute,
    };

class StatusPill extends StatelessWidget {
  const StatusPill(this.s, {super.key});
  final String s;
  @override
  Widget build(BuildContext context) => Pill(s, color: statusColor(s));
}

class Kpi extends StatelessWidget {
  const Kpi(this.label, this.value, {super.key, this.sub, this.accent = false});
  final String label, value;
  final String? sub;
  final bool accent;
  @override
  Widget build(BuildContext context) => Panel(
        color: accent ? C.lime : C.s1,
        border: accent ? C.lime : C.line,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent ? C.limeInk.withAlpha(180) : C.mute)),
          const SizedBox(height: 6),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: display(20, color: accent ? C.limeInk : C.text))),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub!,
                style: TextStyle(
                    fontSize: 11,
                    color: accent ? C.limeInk.withAlpha(170) : C.dim))
          ],
        ]),
      );
}

class SectionHead extends StatelessWidget {
  const SectionHead(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 12, 10),
        child: Row(children: [
          Expanded(child: Text(title, style: display(17))),
          if (action != null)
            TextButton(
                onPressed: onAction,
                child: Text(action!,
                    style: const TextStyle(
                        color: C.lime, fontWeight: FontWeight.w800))),
        ]),
      );
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, this.msg,
      {super.key, this.action, this.onAction});
  final IconData icon;
  final String title, msg;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: C.dim),
            const SizedBox(height: 12),
            Text(title, style: display(16), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(msg,
                style: const TextStyle(color: C.mute),
                textAlign: TextAlign.center),
            if (action != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(action!))
            ],
          ]),
        ),
      );
}

class Meter extends StatelessWidget {
  const Meter(this.value, {super.key, this.color = C.lime});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
            value: value.clamp(0, 1).toDouble(),
            minHeight: 6,
            backgroundColor: C.s3,
            color: color),
      );
}

class Row2 extends StatelessWidget {
  const Row2(this.k, this.v, {super.key, this.bold = false});
  final String k, v;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
              child: Text(k,
                  style: TextStyle(
                      color: bold ? C.text : C.mute,
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          const SizedBox(width: 12),
          Text(v,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
        ]),
      );
}

class Chips extends StatelessWidget {
  const Chips(
      {super.key,
      required this.items,
      required this.value,
      required this.onChanged});
  final List<String> items;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final on = items[i] == value;
            return ChoiceChip(
              label: Text(items[i]),
              selected: on,
              onSelected: (_) => onChanged(items[i]),
              showCheckmark: false,
              backgroundColor: C.s2,
              selectedColor: C.lime,
              labelStyle: TextStyle(
                  color: on ? C.limeInk : C.text, fontWeight: FontWeight.w800),
              side: BorderSide(color: on ? C.lime : C.line),
              shape: const StadiumBorder(),
            );
          },
        ),
      );
}

Widget field(String label, TextEditingController c,
        {String? hint,
        TextInputType? type,
        int lines = 1,
        ValueChanged<String>? onChanged,
        String? prefix}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: C.mute)),
        const SizedBox(height: 6),
        TextField(
            controller: c,
            keyboardType: type,
            maxLines: lines,
            onChanged: onChanged,
            decoration: InputDecoration(hintText: hint, prefixText: prefix)),
      ]),
    );

Future<T?> sheet<T>(BuildContext c, Widget Function(BuildContext) b,
        {bool full = false}) =>
    showModalBottomSheet<T>(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: C.s1,
      constraints: full
          ? null
          : BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .92),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: b(ctx)),
    );

Future<bool> confirm(BuildContext c, String title, String msg,
    {String ok = 'Confirm'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      backgroundColor: C.s2,
      title: Text(title, style: display(16)),
      content: Text(msg, style: const TextStyle(color: C.mute)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok))
      ],
    ),
  );
  return r ?? false;
}
