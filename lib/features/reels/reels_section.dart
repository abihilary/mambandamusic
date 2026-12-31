import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/player_service.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';

class ReelsSection extends ConsumerWidget {
  const ReelsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reels = ref.watch(storeProvider).reels;
    return SizedBox(
      height: 238,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: reels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) => _ReelCard(reel: reels[index], reels: reels, index: index),
      ),
    );
  }
}

class _ReelCard extends ConsumerWidget {
  const _ReelCard({required this.reel, required this.reels, required this.index});
  final ReelPost reel;
  final List<ReelPost> reels;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final artist = store.artist(reel.artistId);
    return AnimatedTap(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReelViewer(reels: reels, initialIndex: index), fullscreenDialog: true)),
      child: SizedBox(
        width: 146,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(fit: StackFit.expand, children: [
            FittedBox(fit: BoxFit.cover, child: SizedBox(width: 238, height: 238, child: CoverArt(reel.coverId, size: 238))),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), Colors.transparent, Color(0xDD000000)], stops: [0, .38, 1]))),
            Positioned(left: 10, top: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: Colors.black.withAlpha(145), borderRadius: BorderRadius.circular(20)), child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.play_arrow_rounded, size: 15, color: C.text), SizedBox(width: 3), Text('REEL', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900))]))),
            if (reel.videoName.isNotEmpty) const Positioned(right: 10, top: 10, child: Icon(Icons.videocam_rounded, color: C.text, size: 19)),
            const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 42)),
            Positioned(left: 10, right: 10, bottom: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(artist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
              const SizedBox(height: 3),
              Text(reel.caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, height: 1.2)),
              const SizedBox(height: 4),
              Row(children: [const Icon(Icons.favorite, color: C.text, size: 13), const SizedBox(width: 4), Text('${reel.likes}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)), const SizedBox(width: 9), const Icon(Icons.mode_comment_outlined, color: C.text, size: 12), const SizedBox(width: 3), Text('${reel.comments.length}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800))]),
            ])),
          ]),
        ),
      ),
    );
  }
}

class ReelViewer extends ConsumerStatefulWidget {
  const ReelViewer({super.key, required this.reels, this.initialIndex = 0});
  final List<ReelPost> reels;
  final int initialIndex;

  @override
  ConsumerState<ReelViewer> createState() => _ReelViewerState();
}

class _ReelViewerState extends ConsumerState<ReelViewer> {
  late final PageController _controller = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: Stack(children: [
          PageView.builder(
            controller: _controller,
            scrollDirection: Axis.vertical,
            itemCount: widget.reels.length,
            itemBuilder: (context, i) => _ReelViewItem(reel: widget.reels[i]),
          ),
          Positioned(left: 8, top: 6, child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: C.text))),
          const Positioned(top: 18, left: 0, right: 0, child: IgnorePointer(child: Center(child: Text('REELS', style: TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 2))))),
        ])),
      );
}

class _ReelViewItem extends ConsumerWidget {
  const _ReelViewItem({required this.reel});
  final ReelPost reel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final artist = s.artist(reel.artistId);
    final track = reel.trackId.isEmpty ? null : s.trackById(reel.trackId);
    return Stack(fit: StackFit.expand, children: [
      FittedBox(fit: BoxFit.cover, child: SizedBox(width: MediaQuery.sizeOf(context).height, height: MediaQuery.sizeOf(context).height, child: CoverArt(reel.coverId, size: MediaQuery.sizeOf(context).height))),
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x55000000), Colors.transparent, Color(0xDD000000)], stops: [0, .42, 1]))),
      const Center(child: Icon(Icons.play_circle_outline_rounded, color: Colors.white54, size: 72)),
      Positioned(right: 14, bottom: 130, child: Column(children: [
        IconButton(onPressed: () => s.toggleReelLike(reel), icon: Icon(reel.liked ? Icons.favorite : Icons.favorite_border, color: reel.liked ? C.pink : C.text, size: 31)),
        Text('${reel.likes}', style: const TextStyle(color: C.text, fontSize: 11, fontWeight: FontWeight.w800)),
        const SizedBox(height: 15),
        IconButton(onPressed: () => _showComments(context, reel), icon: const Icon(Icons.mode_comment_outlined, color: C.text, size: 28)),
        Text('${reel.comments.length}', style: const TextStyle(color: C.text, fontSize: 11, fontWeight: FontWeight.w800)),
        const SizedBox(height: 15),
        IconButton(onPressed: () => toast(context, 'Share preview is simulated'), icon: const Icon(Icons.share_outlined, color: C.text, size: 27)),
      ])),
      Positioned(left: 18, right: 80, bottom: 26, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [CoverArt('av${artist.id}', size: 38, round: true), const SizedBox(width: 10), Expanded(child: Text(artist.name, style: const TextStyle(color: C.text, fontWeight: FontWeight.w900))), const Pill('DEMO', color: C.warn)]),
        const SizedBox(height: 10),
        Text(reel.caption, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
        if (reel.videoName.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text('Local clip preview · ${reel.videoName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.mute, fontSize: 11)),
        ],
        if (track != null) ...[
          const SizedBox(height: 12),
          InkWell(onTap: () => ref.read(playerProvider).playOne(track.$1, track.$2), child: Row(children: [const Icon(Icons.music_note, size: 17, color: C.lime), const SizedBox(width: 5), Expanded(child: Text(track.$1.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 12))), const Icon(Icons.play_arrow, color: C.text, size: 18)])),
        ],
      ])),
    ]);
  }
}

void _showComments(BuildContext context, ReelPost reel) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: C.s1,
    builder: (_) => _CommentsSheet(reel: reel),
  );
}

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({required this.reel});
  final ReelPost reel;
  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _comment = TextEditingController();

  @override
  void dispose() { _comment.dispose(); super.dispose(); }

  void _send() {
    final user = ref.read(storeProvider).user;
    ref.read(storeProvider).addReelComment(widget.reel, user?.name ?? 'Listener', _comment.text);
    _comment.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(storeProvider);
    final userName = ref.read(storeProvider).user?.name ?? 'Listener';
    final height = MediaQuery.sizeOf(context).height * .82;
    return SizedBox(
      height: height,
      child: Scaffold(
        backgroundColor: C.s1,
        resizeToAvoidBottomInset: true,
        body: SafeArea(top: false, bottom: false, child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 6), child: Column(children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: C.dim.withAlpha(140), borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Comments', style: display(18)),
                const SizedBox(height: 2),
                Text('${widget.reel.comments.length} in the conversation', style: const TextStyle(color: C.mute, fontSize: 12)),
              ])),
              IconButton(onPressed: () => Navigator.pop(context), style: IconButton.styleFrom(backgroundColor: C.s2), icon: const Icon(Icons.close, size: 19)),
            ]),
          ])),
          Expanded(child: widget.reel.comments.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 56, height: 56, decoration: BoxDecoration(color: C.s2, borderRadius: BorderRadius.circular(20)), child: const Icon(Icons.forum_outlined, color: C.mute, size: 25)),
                  const SizedBox(height: 12), const Text('Start the conversation', style: TextStyle(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4), const Text('Say something kind about this Reel.', style: TextStyle(color: C.mute, fontSize: 12)),
                ]))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                  itemCount: widget.reel.comments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 17),
                  itemBuilder: (_, i) {
                    final comment = widget.reel.comments[i];
                    final age = DateTime.now().difference(comment.createdAt);
                    final timestamp = age.inMinutes < 1 ? 'now' : age.inHours < 1 ? '${age.inMinutes}m' : age.inDays < 1 ? '${age.inHours}h' : '${age.inDays}d';
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CircleAvatar(radius: 18, backgroundColor: C.lime.withAlpha(24), child: Text(comment.author.isEmpty ? '?' : comment.author[0].toUpperCase(), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 13))),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(13, 10, 14, 11), decoration: BoxDecoration(color: C.s2, borderRadius: const BorderRadius.only(topRight: Radius.circular(18), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(18))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [Expanded(child: Text(comment.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12))), Text(timestamp, style: const TextStyle(color: C.dim, fontSize: 10))]),
                          const SizedBox(height: 4), Text(comment.text, style: const TextStyle(height: 1.35, fontSize: 13)),
                        ])),
                        const Padding(padding: EdgeInsets.only(left: 12, top: 5), child: Row(children: [Text('Like', style: TextStyle(color: C.mute, fontWeight: FontWeight.w800, fontSize: 10)), SizedBox(width: 16), Text('Reply', style: TextStyle(color: C.mute, fontWeight: FontWeight.w800, fontSize: 10))])),
                      ])),
                    ]);
                  },
                )),
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 5), child: Row(children: [
            CircleAvatar(radius: 17, backgroundColor: C.lime.withAlpha(24), child: Text(userName.isEmpty ? '?' : userName[0].toUpperCase(), style: const TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 12))),
            const SizedBox(width: 9),
            Expanded(child: TextField(
              controller: _comment,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: 'Add a comment...',
                filled: true,
                fillColor: C.s2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: C.lime, width: 1)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              ),
            )),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: _send, style: IconButton.styleFrom(backgroundColor: C.lime, foregroundColor: C.limeInk, fixedSize: const Size(42, 42)), icon: const Icon(Icons.arrow_upward_rounded, size: 20)),
          ])),
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Be kind. Comments stay in this demo.', style: TextStyle(color: C.dim, fontSize: 10))),
        ])),
      ),
    );
  }
}
