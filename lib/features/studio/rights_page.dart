import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Local demo onboarding; no personal information is transmitted or stored.
class RightsPage extends StatefulWidget {
  const RightsPage({super.key});
  @override
  State<RightsPage> createState() => _RightsPageState();
}

class _RightsPageState extends State<RightsPage> {
  static const int _supportFee = 3000;
  static const int _sonacamSampleFee = 10000;
  static const int _sacemSampleFee = 15000;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _artist = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _country = TextEditingController(text: 'Cameroon');
  final _work = TextEditingController();
  final List<PlatformFile> _audioFiles = [];
  final List<TextEditingController> _trackTitles = [TextEditingController()];
  final List<_ContributorDraft> _contributors = [];
  String _society = 'SONACAM', _role = 'Songwriter', _releaseType = 'Song', _genre = 'Afrobeats';
  int _step = 0;
  bool _confirmed = false, _checkoutComplete = false;
  int get _societyFee => _society == 'SONACAM' ? _sonacamSampleFee : _sacemSampleFee;
  int get _total => _supportFee + _societyFee;

  @override
  void dispose() {
    for (final c in [_name, _artist, _email, _phone, _country, _work, ..._trackTitles]) { c.dispose(); }
    for (final c in _contributors) { c.dispose(); }
    super.dispose();
  }

  String? _required(String? v) => v == null || v.trim().isEmpty ? 'Please complete this field' : null;
  String? _emailValid(String? v) => v == null || !v.contains('@') || !v.contains('.') ? 'Enter a valid email address' : null;

  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: _releaseType != 'Song');
    if (result == null || result.files.isEmpty) return;
    setState(() {
      if (_releaseType == 'Song') {
        _audioFiles..clear()..add(result.files.first);
        if (_work.text.trim().isEmpty) _work.text = _withoutExtension(result.files.first.name);
      } else {
        for (final file in result.files) {
          if (!_audioFiles.any((existing) => existing.name == file.name && existing.size == file.size)) _audioFiles.add(file);
        }
        _syncTrackTitles();
      }
    });
  }

  String _withoutExtension(String name) => name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' ');

  void _syncTrackTitles() {
    final old = _trackTitles.map((c) => c.text).toList();
    for (final c in _trackTitles) { c.dispose(); }
    _trackTitles
      ..clear()
      ..addAll(List.generate(_audioFiles.length, (i) => TextEditingController(text: i < old.length && old[i].trim().isNotEmpty ? old[i] : _withoutExtension(_audioFiles[i].name))));
  }

  void _removeAudio(int index) {
    setState(() {
      _audioFiles.removeAt(index);
      if (_releaseType != 'Song' && index < _trackTitles.length) _trackTitles.removeAt(index).dispose();
    });
  }

  void _next() {
    if (_step == 1 && !(_form.currentState?.validate() ?? false)) return;
    if (_step == 2 && !(_form.currentState?.validate() ?? false)) return;
    if (_step == 2 && _audioFiles.isEmpty) { toast(context, 'Add at least one song audio file'); return; }
    if (_step == 2 && _releaseType == 'Song' && _audioFiles.length != 1) { toast(context, 'A song release needs exactly one audio file'); return; }
    if (_step == 2 && _releaseType == 'EP' && _audioFiles.length > 6) { toast(context, 'An EP can contain up to 6 tracks'); return; }
    if (_step == 3 && !_confirmed) { toast(context, 'Confirm the demo terms to continue'); return; }
    if (_step == 3) { setState(() => _checkoutComplete = true); return; }
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) => _checkoutComplete ? _receipt() : ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          Panel(color: C.s2, border: C.lime.withAlpha(70), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Icon(Icons.verified_user_outlined, color: C.lime, size: 30), const SizedBox(width: 12), Expanded(child: Text('Rights services', style: display(17)))]),
            const SizedBox(height: 10),
            const Text('Mambanda helps independent artists prepare an application with the music-rights organization they choose.', style: TextStyle(color: C.mute, height: 1.45)),
          ])),
          const SizedBox(height: 16),
          Text('STEP ${_step + 1} OF 4  ·  ${['SERVICE', 'YOUR DETAILS', 'YOUR WORK', 'FEES & CONSENT'][_step]}', style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 11)),
          const SizedBox(height: 8), Meter((_step + 1) / 4),
          const SizedBox(height: 16),
          Form(key: _form, child: _content()),
          const SizedBox(height: 16),
          Row(children: [
            if (_step > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() => _step--), child: const Text('Back'))),
            if (_step > 0) const SizedBox(width: 10),
            Expanded(flex: 2, child: FilledButton.icon(onPressed: _next, icon: Icon(_step == 3 ? Icons.credit_card : Icons.arrow_forward), label: Text(_step == 3 ? 'Pay demo total · $_total FCFA' : 'Continue'))),
          ]),
          const SizedBox(height: 12),
          const Text('Demo prices are illustrative. No account is created and no payment is taken.', textAlign: TextAlign.center, style: TextStyle(color: C.dim, fontSize: 11)),
        ],
      );

  Widget _content() => switch (_step) {
        0 => _serviceStep(),
        1 => _detailsStep(),
        2 => _workStep(),
        _ => _feesStep(),
      };

  Widget _serviceStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Choose the service', style: display(18)),
        const SizedBox(height: 6),
        const Text('Mambanda support plus the selected organization’s sample fee.', style: TextStyle(color: C.mute)),
        const SizedBox(height: 14),
        _serviceCard('SONACAM', 'Cameroon', 'A local pathway for music authors, composers and publishers.'),
        const SizedBox(height: 10),
        _serviceCard('SACEM', 'International guidance', 'Explore its work declarations and membership eligibility. SACEM decides eligibility.'),
        const SizedBox(height: 14), _feePanel(),
      ]);

  Widget _serviceCard(String name, String region, String description) => Panel(
        onTap: () => setState(() => _society = name), border: _society == name ? C.lime : C.line,
        color: _society == name ? C.s2 : C.s1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(name == 'SONACAM' ? Icons.music_note : Icons.public, color: _society == name ? C.lime : C.mute), const SizedBox(width: 10), Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))), Icon(_society == name ? Icons.radio_button_checked : Icons.radio_button_off, color: _society == name ? C.lime : C.dim)]),
          Padding(padding: const EdgeInsets.only(left: 34, top: 3), child: Text(region, style: const TextStyle(color: C.lime, fontSize: 12, fontWeight: FontWeight.w700))),
          const SizedBox(height: 8), Text(description, style: const TextStyle(color: C.mute, height: 1.4)),
        ]),
      );

  Widget _detailsStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your account details', style: display(18)),
        const SizedBox(height: 6), const Text('These details form the artist profile in this demo application.', style: TextStyle(color: C.mute)),
        const SizedBox(height: 14),
        _field('Full legal name', _name, validator: _required, hint: 'As shown on your identification'),
        _field('Artist or stage name', _artist, validator: _required),
        _field('Email address', _email, validator: _emailValid, keyboard: TextInputType.emailAddress),
        _field('Phone number', _phone, validator: _required, keyboard: TextInputType.phone, hint: '+237 ...'),
        _field('Country of residence', _country, validator: _required),
      ]);

  Widget _workStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your music and contributors', style: display(18)),
        const SizedBox(height: 6), const Text('Add a work and the people who helped create it.', style: TextStyle(color: C.mute)),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(initialValue: _role, decoration: const InputDecoration(labelText: 'Your role on this release'), items: const ['Songwriter', 'Cowriter', 'Composer', 'Lyricist', 'Producer', 'Singer / performer', 'Publisher'].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(), onChanged: (v) => setState(() => _role = v ?? _role)),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(initialValue: _releaseType, decoration: const InputDecoration(labelText: 'Release type'), items: const ['Song', 'EP', 'Album'].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(), onChanged: (v) => setState(() { _releaseType = v ?? _releaseType; if (_releaseType != 'Song' && _audioFiles.isNotEmpty) _syncTrackTitles(); })),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: _pickAudio, icon: const Icon(Icons.upload_file), label: Text(_audioFiles.isEmpty ? (_releaseType == 'Song' ? 'Upload song audio' : 'Upload album / EP audio files') : 'Add or replace audio files')),
        const SizedBox(height: 4),
        const Text('Choose audio files from your device. Files stay local in this simulation.', style: TextStyle(color: C.dim, fontSize: 11)),
        const SizedBox(height: 8),
        for (var i = 0; i < _audioFiles.length; i++)
          Panel(margin: const EdgeInsets.only(bottom: 7), pad: 10, child: Row(children: [
            const Icon(Icons.audio_file_outlined, color: C.lime), const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_audioFiles[i].name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('${(_audioFiles[i].size / (1024 * 1024)).toStringAsFixed(1)} MB', style: const TextStyle(color: C.dim, fontSize: 11)),
            ])),
            IconButton(tooltip: 'Remove audio file', onPressed: () => _removeAudio(i), icon: const Icon(Icons.close, size: 18, color: C.mute)),
          ])),
        const SizedBox(height: 14),
        _field(_releaseType == 'Song' ? 'Song title' : 'Release title', _work, validator: _required, hint: 'Enter the exact title'),
        DropdownButtonFormField<String>(initialValue: _genre, decoration: const InputDecoration(labelText: 'Primary genre'), items: const ['Afrobeats', 'Afropop', 'Makossa', 'Bikutsi', 'Hip-hop / Rap', 'Gospel', 'R&B / Soul', 'Reggae / Dancehall', 'Jazz', 'Traditional', 'Other'].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(), onChanged: (v) => setState(() => _genre = v ?? _genre)),
        if (_releaseType != 'Song') ...[
          const SizedBox(height: 18),
          Row(children: [Expanded(child: Text('Track list', style: display(15))), Text('${_trackTitles.length} tracks', style: const TextStyle(color: C.mute, fontSize: 12))]),
          for (var i = 0; i < _trackTitles.length; i++) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _field('Track ${i + 1} title', _trackTitles[i], validator: _required)),
            if (_trackTitles.length > 1) IconButton(onPressed: () => _removeAudio(i), icon: const Icon(Icons.remove_circle_outline, color: C.mute)),
          ]),
        ],
        const SizedBox(height: 14),
        Row(children: [Expanded(child: Text('Other contributors', style: display(15))), TextButton.icon(onPressed: () => setState(() => _contributors.add(_ContributorDraft())), icon: const Icon(Icons.person_add_alt_1, size: 18), label: const Text('Add'))]),
        const Text('Add other people involved in the release. You can leave this blank if there are none.', style: TextStyle(color: C.mute, fontSize: 12)),
        const SizedBox(height: 8),
        for (var i = 0; i < _contributors.length; i++) _contributorCard(i),
        const Panel(color: C.s2, child: Text('Only enter ownership splits all contributors have agreed to. Document uploads can be added when real applications are enabled.', style: TextStyle(color: C.mute, height: 1.4))),
      ]);

  Widget _contributorCard(int index) {
    final person = _contributors[index];
    return Panel(margin: const EdgeInsets.only(bottom: 10), pad: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text('Contributor ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w900))), IconButton(tooltip: 'Remove contributor', onPressed: () => setState(() => _contributors.removeAt(index).dispose()), icon: const Icon(Icons.close, size: 18, color: C.mute))]),
      _field('Full name', person.name, validator: _required),
      _field('Email address', person.email, validator: _emailValid, keyboard: TextInputType.emailAddress),
      DropdownButtonFormField<String>(initialValue: person.role, decoration: const InputDecoration(labelText: 'Contribution'), items: const ['Songwriter', 'Producer', 'Cowriter', 'Composer', 'Lyricist', 'Vocalist / performer', 'Publisher', 'Other'].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(), onChanged: (v) => setState(() => person.role = v ?? person.role)),
      const SizedBox(height: 12),
      _field('Agreed ownership share (%)', person.share, validator: (v) { if (v == null || v.trim().isEmpty) return null; final n = int.tryParse(v.trim()); return n == null || n < 0 || n > 100 ? 'Enter a percentage from 0 to 100' : null; }, keyboard: const TextInputType.numberWithOptions(decimal: false), hint: 'Optional'),
    ]));
  }

  Widget _feesStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Review the fees', style: display(18)),
        const SizedBox(height: 6), Text('Selected organization: $_society', style: const TextStyle(color: C.lime, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14), _feePanel(),
        const SizedBox(height: 12),
        Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Application summary', style: TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 8),
          _summaryRow('Artist', _artist.text.trim()), _summaryRow('Applicant', _name.text.trim()), _summaryRow('Email', _email.text.trim()),
          _summaryRow('Phone', _phone.text.trim()), _summaryRow('Country', _country.text.trim()), _summaryRow('Role', _role),
          _summaryRow('Release', '$_releaseType · ${_work.text.trim()}'), _summaryRow('Genre', _genre),
          _summaryRow('Audio files', _audioFiles.map((f) => f.name).join(', ')),
          if (_releaseType != 'Song') _summaryRow('Tracks', _trackTitles.map((t) => t.text.trim()).where((t) => t.isNotEmpty).join(', ')),
          for (var i = 0; i < _contributors.length; i++)
            if (_contributors[i].name.text.trim().isNotEmpty)
              _summaryRow('Contributor ${i + 1}', '${_contributors[i].name.text.trim()} · ${_contributors[i].role}${_contributors[i].share.text.trim().isEmpty ? '' : ' · ${_contributors[i].share.text.trim()}%'}'),
        ])),
        const SizedBox(height: 12),
        Panel(color: C.s2, child: CheckboxListTile(
          value: _confirmed, onChanged: (v) => setState(() => _confirmed = v ?? false), activeColor: C.lime, checkColor: C.limeInk,
          contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading,
          title: const Text('I confirm these demo details and understand the sample fee breakdown.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          subtitle: const Text('This does not authorize a real application or charge.', style: TextStyle(color: C.mute, fontSize: 11)),
        )),
        const SizedBox(height: 8),
        const Text('Organization fees and eligibility must be confirmed with the organization before a real application.', style: TextStyle(color: C.dim, fontSize: 11, height: 1.4)),
      ]);

  Widget _feePanel() => Panel(color: C.s2, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ILLUSTRATIVE DEMO PRICES', style: TextStyle(color: C.warn, fontWeight: FontWeight.w900, fontSize: 11)),
        const SizedBox(height: 8), const Row2('Mambanda application support', '$_supportFee FCFA'),
        Row2('$_society sample fee', '$_societyFee FCFA'), const Divider(height: 20),
        Row2('Demo total', '$_total FCFA', bold: true), const SizedBox(height: 5),
        const Text('These placeholders are not confirmed or published organization fees.', style: TextStyle(color: C.dim, fontSize: 11)),
      ]));

  Widget _field(String label, TextEditingController controller, {String? Function(String?)? validator, String? hint, TextInputType? keyboard, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(controller: controller, validator: validator, keyboardType: keyboard, maxLines: lines, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: label, hintText: hint)),
      );

  Widget _summaryRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(width: 82, child: Text(label, style: const TextStyle(color: C.mute))),
          Expanded(child: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _receipt() => ListView(padding: const EdgeInsets.all(20), children: [
        const SizedBox(height: 20), const Icon(Icons.check_circle, color: C.lime, size: 62), const SizedBox(height: 14),
        Text('Demo application prepared', style: display(20), textAlign: TextAlign.center), const SizedBox(height: 8),
        const Text('The sample checkout completed and a local application preview was created.', textAlign: TextAlign.center, style: TextStyle(color: C.mute, height: 1.45)),
        const SizedBox(height: 20),
        Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row2('Reference', 'MMB-RGT-DEMO'), Row2('Artist', _artist.text.trim()), Row2('Organization', _society), Row2('Release', '$_releaseType · ${_work.text.trim()}'), Row2('Genre', _genre), Row2('Audio files', '${_audioFiles.length} selected'), Row2('Sample amount', '$_total FCFA', bold: true),
          const Divider(height: 20), const Text('No money was charged. No external account was opened and no application was sent.', style: TextStyle(color: C.warn, fontWeight: FontWeight.w800, height: 1.4)),
        ])),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => setState(() { _checkoutComplete = false; _step = 0; _confirmed = false; }), child: const Text('Start another demo application')),
      ]);
}

class _ContributorDraft {
  final name = TextEditingController();
  final email = TextEditingController();
  final share = TextEditingController();
  String role = 'Cowriter';
  void dispose() { name.dispose(); email.dispose(); share.dispose(); }
}
