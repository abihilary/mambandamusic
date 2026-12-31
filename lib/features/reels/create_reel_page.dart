import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';

class CreateReelPage extends ConsumerStatefulWidget {
  const CreateReelPage({super.key});

  @override
  ConsumerState<CreateReelPage> createState() => _CreateReelPageState();
}

class _CreateReelPageState extends ConsumerState<CreateReelPage> {
  final _caption = TextEditingController();
  PlatformFile? _clip;
  String _trackId = '';

  @override
  void dispose() { _caption.dispose(); super.dispose(); }

  Future<void> _pickClip() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (!mounted || !(result?.files.isNotEmpty ?? false)) return;
    setState(() => _clip = result!.files.first);
  }

  void _publish() {
    if (_clip == null) { toast(context, 'Choose a video clip first'); return; }
    ref.read(storeProvider).addReel(caption: _caption.text.trim().isEmpty ? 'New reel' : _caption.text.trim(), videoName: _clip!.name, videoPath: _clip!.path, trackId: _trackId);
    setState(() { _clip = null; _caption.clear(); _trackId = ''; });
    toast(context, 'Reel added to the home demo feed');
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    final tracks = store.live.expand((release) => release.tracks.map((track) => (track: track, release: release))).toList();
    final selected = tracks.where((item) => item.track.id == _trackId).firstOrNull;
    return LayoutBuilder(builder: (context, constraints) {
      final previewWidth = (constraints.maxWidth - 44).clamp(210.0, 280.0).toDouble();
      return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
        const Text('MAMBANDA STUDIO  /  SHORT VIDEO', style: TextStyle(color: C.lime, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 7),
        Text('Create a Reel', style: display(22)),
        const SizedBox(height: 5),
        const Text('Share a moment with your music community.', style: TextStyle(color: C.mute, fontSize: 13)),
        const SizedBox(height: 20),
        Center(child: ClipRRect(borderRadius: BorderRadius.circular(24), child: SizedBox(width: previewWidth, height: previewWidth * 1.34, child: Stack(fit: StackFit.expand, children: [
          FittedBox(fit: BoxFit.cover, child: SizedBox(width: 300, height: 300, child: CoverArt('reel-create-${_clip?.name ?? 'empty'}', size: 300))),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x33000000), Color(0x99000000)]))),
          Positioned(left: 12, top: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.black.withAlpha(145), borderRadius: BorderRadius.circular(30)), child: const Text('9:16 PREVIEW', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .7)))),
          Center(child: Icon(_clip == null ? Icons.add_rounded : Icons.play_circle_fill_rounded, size: _clip == null ? 46 : 62, color: C.text.withAlpha(230))),
          Positioned(left: 18, right: 18, bottom: 18, child: Text(_clip?.name ?? 'Your video preview', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
        ])))),
        const SizedBox(height: 14),
        Material(color: C.s2, borderRadius: BorderRadius.circular(17), child: InkWell(borderRadius: BorderRadius.circular(17), onTap: _pickClip, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13), child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: C.lime.withAlpha(24), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.video_library_outlined, color: C.lime, size: 21)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_clip == null ? 'Choose a video' : 'Change video', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)), Text(_clip == null ? 'Select a clip from your device' : '${(_clip!.size / (1024 * 1024)).toStringAsFixed(1)} MB · local demo', style: const TextStyle(color: C.mute, fontSize: 11))])),
          const Icon(Icons.chevron_right_rounded, color: C.mute),
        ])))),
        const SizedBox(height: 22),
        const Text('CAPTION', style: TextStyle(color: C.mute, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 8),
        Container(decoration: BoxDecoration(color: C.s2, borderRadius: BorderRadius.circular(17)), child: TextField(controller: _caption, maxLines: 3, maxLength: 180, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Write a caption...', counterStyle: TextStyle(color: C.dim), border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.fromLTRB(15, 14, 15, 6)))),
        const SizedBox(height: 20),
        const Text('ADD A SOUND', style: TextStyle(color: C.mute, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 8),
        Container(decoration: BoxDecoration(color: C.s2, borderRadius: BorderRadius.circular(17)), child: DropdownButtonFormField<String>(
          value: _trackId,
          icon: const Icon(Icons.expand_more_rounded, color: C.mute),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.music_note_rounded, color: C.lime), border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.symmetric(vertical: 13)),
          items: [const DropdownMenuItem(value: '', child: Text('Original video sound')), for (final item in tracks) DropdownMenuItem(value: item.track.id, child: Text('${item.track.title} · ${store.artist(item.release.artistId).name}', overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _trackId = v ?? ''),
        )),
        if (selected != null) Padding(padding: const EdgeInsets.only(top: 8, left: 3), child: Text('${selected.track.title} · ${store.artist(selected.release.artistId).name}', style: const TextStyle(color: C.lime, fontSize: 12, fontWeight: FontWeight.w800))),
        const SizedBox(height: 22),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _publish, icon: const Icon(Icons.send_rounded), label: const Text('Share to Reels'))),
        const SizedBox(height: 10),
        const Text('Demo only · Your video stays on this device and is not uploaded.', textAlign: TextAlign.center, style: TextStyle(color: C.dim, fontSize: 10, height: 1.4)),
      ]);
    });
  }
}
