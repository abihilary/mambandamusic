import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player_service.dart';

/// Set in `main` once the phone's media controls are ready. Null in tests and
/// on devices without them.
final lockScreenProvider = Provider<LockScreen?>((ref) => null);

/// The song on the lock screen, in the notification, on headphones and in cars.
class LockScreen extends BaseAudioHandler {
  PlayerService? player;

  static Future<LockScreen?> start() async {
    try {
      return await AudioService.init(
        builder: LockScreen.new,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.mambanda.music.playback', androidNotificationChannelName: 'Music playback',
          androidNotificationIcon: 'drawable/ic_notification', androidNotificationOngoing: true, androidStopForegroundOnPause: true,
        ),
      );
    } catch (_) {
      return null; // the app still plays while it is open
    }
  }

  void show({required MediaItem? item, required bool playing, required bool loading, required Duration position}) {
    if (mediaItem.value != item) mediaItem.add(item);
    playbackState.add(PlaybackState(
      controls: item == null ? [] : [MediaControl.skipToPrevious, playing ? MediaControl.pause : MediaControl.play, MediaControl.skipToNext],
      systemActions: const {MediaAction.seek}, androidCompactActionIndices: item == null ? null : const [0, 1, 2],
      processingState: item == null ? AudioProcessingState.idle : loading ? AudioProcessingState.loading : AudioProcessingState.ready,
      playing: playing, updatePosition: position,
    ));
  }

  @override
  Future<void> play() async => player?.resume();
  @override
  Future<void> pause() async => player?.pause();
  @override
  Future<void> skipToNext() async => player?.next();
  @override
  Future<void> skipToPrevious() async => player?.prev();
  @override
  Future<void> seek(Duration position) async => player?.seek(position);
  @override
  Future<void> stop() async {
    await player?.close();
    await super.stop();
  }
}
