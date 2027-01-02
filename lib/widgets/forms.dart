import 'package:flutter/material.dart';
import '../core/fmt.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/problem.dart';
import 'common.dart';

/// A sheet with fields and one button. It stays open and says why until
/// [onSave] works: that answers what is wrong, or null. True once saved.
Future<bool> formSheet(BuildContext context,
        {required String title, String? intro, required String button, required List<Widget> Function(StateSetter set) fields, required Future<String?> Function() onSave}) async =>
    await sheet<bool>(context, (_) => _FormSheet(title, intro, button, fields, onSave)) ?? false;

class _FormSheet extends StatefulWidget {
  const _FormSheet(this.title, this.intro, this.button, this.fields, this.onSave);
  final String title, button;
  final String? intro;
  final List<Widget> Function(StateSetter set) fields;
  final Future<String?> Function() onSave;
  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  bool _busy = false;
  String? _wrong;

  Future<void> _save() async {
    setState(() { _busy = true; _wrong = null; });
    String? wrong;
    try {
      wrong = await widget.onSave();
    } catch (e) {
      wrong = problem(e);
    }
    if (!mounted) return;
    if (wrong == null) return Navigator.pop(context, true);
    setState(() { _busy = false; _wrong = wrong; });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 8, 20, 18), children: [
              Text(widget.title, style: display(18)),
              if (widget.intro != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.intro!, style: const TextStyle(color: C.mute, height: 1.4))),
              const SizedBox(height: 18),
              ...widget.fields(setState),
            ]),
          ),
          // Outside the list, so the keyboard never hides them.
          if (_wrong != null) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 14), child: Semantics(liveRegion: true, child: Text(_wrong!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700)))),
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'One moment…' : widget.button))),
        ]),
      );
}

/// Asks for the mobile money account that should be paid.
Future<bool> payeeSheet(BuildContext context, {required String title, required String intro, required String button, Payee? start, required Future<void> Function(Payee to) onSave}) {
  final phone = TextEditingController(text: start?.phone), name = TextEditingController(text: start?.name);
  var network = start?.network ?? 'MTN';
  return formSheet(context,
      title: title, intro: intro, button: button,
      fields: (set) => [
            Wrap(spacing: 8, children: [for (final (id, label) in const [('MTN', 'MTN MoMo'), ('Orange', 'Orange Money')]) ChoiceChip(label: Text(label), selected: network == id, onSelected: (_) => set(() => network = id))]),
            const SizedBox(height: 14),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number', hintText: '6XX XX XX XX')),
            const SizedBox(height: 14),
            TextField(controller: name, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name on the account', counterText: '')),
          ],
      onSave: () async {
        if (!validPhone(phone.text, network)) return 'Enter a full $network number, like 6XX XX XX XX.';
        if (name.text.trim().length < 2) return 'Enter the name on the account.';
        await onSave(Payee(network, phone.text, name.text.trim()));
        return null;
      });
}
