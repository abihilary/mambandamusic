import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/pick.dart';
import '../../core/theme.dart';
import '../../data/repositories/account_repository.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../auth/welcome_page.dart' show problem;

/// What Studio shows someone without an artist profile that can be used.
class StudioDoor extends ConsumerWidget {
  const StudioDoor({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    if (s.user?.guest ?? true) {
      return Empty(Icons.graphic_eq, 'Mambanda Studio', 'Sign in to set up your artist profile, release music and sell tickets.', action: 'Sign in or create an account', onAction: s.leaveGuest);
    }
    if (s.profile?.state == 'suspended') {
      return const Empty(Icons.pause_circle_outline, 'Your artist profile is suspended', 'Your music is hidden from listeners. Contact Mambanda support to find out why.');
    }
    return ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 40), children: [
      Text(s.profile == null ? 'Set up your artist profile' : 'Your request was not approved', style: display(24)),
      const SizedBox(height: 8),
      Text(s.profile == null ? 'We check every new artist before their profile shows in the app.' : s.profile!.note, style: const TextStyle(color: C.mute, height: 1.4)),
      const SizedBox(height: 20),
      ArtistForm(button: s.profile == null ? 'Send for approval' : 'Send again', done: 'Sent. We will check your artist profile.'),
    ]);
  }
}

class ArtistForm extends ConsumerStatefulWidget {
  const ArtistForm({super.key, required this.button, required this.done, this.onDone});
  final String button, done;
  final VoidCallback? onDone;
  @override
  ConsumerState<ArtistForm> createState() => _ArtistFormState();
}

class _ArtistFormState extends ConsumerState<ArtistForm> {
  late final ArtistProfile? _was = ref.read(storeProvider).profile;
  late final _name = TextEditingController(text: _was?.name), _city = TextEditingController(text: _was?.city), _bio = TextEditingController(text: _was?.bio);
  static const _genres = ['Makossa', 'Bikutsi', 'Afrobeats', 'Hip-Hop', 'Gospel', 'Soul', 'R&B', 'Electronic', 'Dance', 'World', 'Folk'];
  late String? _genre = (_was?.genre ?? '').isEmpty ? null : _was!.genre;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final missing = _name.text.trim().isEmpty ? 'Enter your artist name.' : _genre == null ? 'Choose a genre.' : _city.text.trim().isEmpty ? 'Enter your city.' : null;
    setState(() { _error = missing; _busy = missing == null; });
    if (missing != null) return;
    try {
      await ref.read(storeProvider).applyAsArtist(name: _name.text.trim(), genre: _genre!, city: _city.text.trim(), bio: _bio.text.trim());
      if (!mounted) return;
      toast(context, widget.done);
      widget.onDone?.call();
    } catch (e) {
      if (mounted) setState(() => _error = problem(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _photo() async {
    final path = await pickImage();
    if (path == null) return;
    final wrong = await imageProblem(path, side: 600, square: false);
    if (!mounted) return;
    setState(() { _error = wrong; _busy = wrong == null; });
    if (wrong != null) return;
    try {
      await ref.read(storeProvider).savePhoto(File(path));
      if (mounted) toast(context, 'Photo saved');
    } catch (e) {
      if (mounted) setState(() => _error = problem(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final photo = ref.watch(storeProvider).profile?.photo;
    final fixed = _was?.state == 'approved';
    Widget gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 14), child: w);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (fixed && !kIsWeb && ref.read(storeProvider).studio != null) gap(Row(children: [
        CoverArt(_was!.id, size: 72, path: photo, round: true),
        const SizedBox(width: 16),
        OutlinedButton(onPressed: _busy ? null : _photo, child: Text(photo == null ? 'Add a photo' : 'Change photo')),
      ])),
      gap(TextField(controller: _name, enabled: !fixed, maxLength: 120, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Artist name', counterText: '', helperText: fixed ? 'Contact us to change an approved name.' : null))),
      gap(DropdownButtonFormField<String>(
        initialValue: _genre, dropdownColor: C.s2, decoration: const InputDecoration(labelText: 'Genre'),
        items: [for (final g in {..._genres, if (_genre != null) _genre!}) DropdownMenuItem(value: g, child: Text(g))],
        onChanged: (v) => setState(() => _genre = v),
      )),
      gap(TextField(controller: _city, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'City', counterText: ''))),
      gap(TextField(controller: _bio, maxLength: 2000, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'About you (optional)', counterText: ''))),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(_error!, style: const TextStyle(color: C.bad, fontWeight: FontWeight.w700))),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending…' : widget.button))),
    ]);
  }
}
