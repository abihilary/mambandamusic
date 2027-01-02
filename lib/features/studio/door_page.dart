import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';

/// Checks tickets at the door, with or without a connection.
class DoorPage extends ConsumerStatefulWidget {
  const DoorPage({super.key, required this.event, required this.code, required this.title});
  final String event, code, title;
  @override
  ConsumerState<DoorPage> createState() => _DoorPageState();
}

class _DoorPageState extends ConsumerState<DoorPage> with WidgetsBindingObserver {
  late final AppStore _store = ref.read(storeProvider);
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  final _typed = TextEditingController();
  String? _failed;
  Scan? _last;
  bool _checking = false;

  /// The camera sees the same ticket many times a second.
  String _seen = '';
  DateTime _seenAt = DateTime(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.doorShown(true);
    scheduleMicrotask(_open);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.doorShown(false);
    _camera.dispose();
    _typed.dispose();
    super.dispose();
  }

  /// Another app gets the camera while this one is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_camera.value.isInitialized) return;
    if (state == AppLifecycleState.resumed) unawaited(_camera.start());
    if (state == AppLifecycleState.inactive) unawaited(_camera.stop());
  }

  Future<void> _open() async {
    setState(() => _failed = null);
    try {
      await _store.openDoor(widget.event, widget.code);
    } catch (e) {
      if (mounted) setState(() => _failed = problem(e));
    }
  }

  Future<void> _check(String raw) async {
    final now = DateTime.now();
    if (_checking || raw.trim().isEmpty || _store.door == null) return;
    if (raw == _seen && now.difference(_seenAt) < const Duration(seconds: 4)) { _seenAt = now; return; }
    setState(() => _checking = true);
    final scan = await _store.letIn(raw);
    if (!mounted) return;
    _seen = raw;
    _seenAt = DateTime.now();
    unawaited(scan.result == 'ok' ? HapticFeedback.mediumImpact() : HapticFeedback.vibrate());
    setState(() { _last = scan; _checking = false; });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider), d = s.door;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title, style: display(16))),
      body: _failed != null ? Empty(Icons.cloud_off, 'The ticket list could not be loaded', _failed!, action: 'Try again', onAction: _open)
          : d == null || d.event != widget.event ? const Center(child: CircularProgressIndicator(color: C.lime))
          : ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 30 + MediaQuery.paddingOf(context).bottom), children: [
              Text('${fmtN(d.inside)} of ${many(d.tickets.length, 'ticket')} let in', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 2),
              Text(
                s.doorProblem ?? (s.doorOnline ? 'Connected. A ticket works once, at any door.' : 'No connection. This phone checks the tickets${d.queue.isEmpty ? '' : ', and sends ${fmtN(d.queue.length)} later'}.'),
                style: TextStyle(color: s.doorOnline ? C.mute : C.warn, height: 1.4),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 280,
                  child: Stack(fit: StackFit.expand, children: [
                    MobileScanner(
                      controller: _camera,
                      onDetect: (c) { final v = c.barcodes.firstOrNull?.rawValue; if (v != null) _check(v); },
                      errorBuilder: (_, error, __) => ColoredBox(color: C.s1, child: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
                        error.errorCode == MobileScannerErrorCode.permissionDenied ? 'Allow the camera for Mambanda Music in your phone’s settings, or type the codes below.' : 'The camera is not available. Type the codes below.',
                        textAlign: TextAlign.center, style: const TextStyle(color: C.mute),
                      )))),
                    ),
                    Positioned(right: 8, bottom: 8, child: ValueListenableBuilder(valueListenable: _camera, builder: (_, v, __) => v.torchState == TorchState.unavailable ? const SizedBox.shrink() : IconButton.filled(
                      tooltip: 'Light', style: IconButton.styleFrom(backgroundColor: C.bg.withAlpha(170), foregroundColor: C.text),
                      onPressed: _camera.toggleTorch, icon: Icon(v.torchState == TorchState.on ? Icons.flashlight_on : Icons.flashlight_off),
                    ))),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              _answer(),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextField(controller: _typed, textCapitalization: TextCapitalization.characters, autocorrect: false, decoration: const InputDecoration(labelText: 'Or type the code'), onSubmitted: (_) => _type())),
                const SizedBox(width: 10),
                FilledButton(onPressed: _type, child: const Text('Check')),
              ]),
              if (d.log.length > 1) Padding(padding: const EdgeInsets.only(top: 22, bottom: 4), child: Text('Checked before', style: display(16))),
              for (final x in d.log.skip(1).take(20)) _row(x),
            ]),
    );
  }

  void _type() {
    _seen = '';
    _check(_typed.text);
    _typed.clear();
  }

  static (String, String, Color, IconData) _words(Scan x) => switch (x.result) {
        'ok' => ('Let them in', x.type, C.lime, Icons.check_circle),
        'used' => ('Already used', [if (x.type.isNotEmpty) x.type, if (x.before != null) 'let in at ${fmtTime(x.before!)}'].join(', '), C.bad, Icons.cancel),
        _ => ('Not a ticket for this show', '', C.bad, Icons.cancel),
      };

  Widget _answer() {
    final x = _last;
    if (_checking || x == null) {
      return Panel(pad: 18, child: Text(_checking ? 'Checking…' : 'Point the camera at the code on the ticket.', style: const TextStyle(color: C.mute, fontWeight: FontWeight.w700)));
    }
    final (title, sub, color, icon) = _words(x);
    return Semantics(
      liveRegion: true,
      child: Panel(
        color: color.withAlpha(36), border: color, pad: 18,
        child: Row(children: [
          Icon(icon, color: color, size: 34),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: display(19)), if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontWeight: FontWeight.w700))])),
        ]),
      ),
    );
  }

  Widget _row(Scan x) {
    final (title, sub, color, icon) = _words(x);
    return ListTile(
      contentPadding: EdgeInsets.zero, dense: true, leading: Icon(icon, color: color),
      title: Text([title, if (sub.isNotEmpty) sub].join(', '), style: const TextStyle(fontWeight: FontWeight.w700)), trailing: Text(fmtTime(x.at), style: const TextStyle(color: C.mute)),
    );
  }
}
