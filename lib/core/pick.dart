import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';

/// Songs chosen from the phone's files. By file ending, because asking an
/// iPhone for "audio" opens Apple Music instead.
Future<List<PlatformFile>> pickSongs({bool several = true, List<String> endings = const ['mp3', 'm4a', 'aac', 'wav']}) async {
  final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: endings, allowMultiple: several);
  return [for (final f in picked?.files ?? const <PlatformFile>[]) if (f.path != null) f];
}

/// An image as it is. Left alone, the picker saves it again at 30% quality.
Future<String?> pickImage() async => (await FilePicker.platform.pickFiles(type: FileType.image, compressionQuality: 0))?.files.single.path;

String songTitle(String fileName) {
  final t = fileName.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'^\d+[\s._-]+'), '').replaceAll(RegExp(r'[_\s]+'), ' ').trim();
  return t.isEmpty ? 'Untitled' : t;
}

/// Length in seconds, or 0 if the file can't be opened as audio.
Future<int> songLength(String path) async {
  final p = AudioPlayer();
  try {
    return (await p.setFilePath(path))?.inSeconds ?? 0;
  } catch (_) {
    return 0;
  } finally {
    await p.dispose();
  }
}

/// Why a song can't be uploaded, or null.
String? songProblem({required String name, required int bytes, required int seconds}) {
  if (!RegExp(r'\.(mp3|m4a)$', caseSensitive: false).hasMatch(name)) return 'Use an MP3 or M4A file.';
  if (bytes > 50 * 1024 * 1024) return 'This file is over 50 MB.';
  if (seconds == 0) return 'This file could not be opened as audio.';
  if (seconds < 10) return 'A song must last at least 10 seconds.';
  // Listeners pay for every byte, so nothing larger than 320 kbps plus its cover.
  if ((bytes - 3 * 1024 * 1024) * 8 / seconds > 340000) return 'This file is too large for its length. Save it as MP3 at 320 kbps or less.';
  return null;
}

/// Why an image can't be used, or null. It must be at least [side] pixels wide and high.
Future<String?> imageProblem(String path, {required int side, bool square = true}) async {
  if (!RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(path)) return 'Use a JPG, PNG or WebP image.';
  final file = File(path);
  if (await file.length() > 5 * 1024 * 1024) return 'This image is over 5 MB.';
  try {
    final data = await ui.ImmutableBuffer.fromFilePath(path);
    final image = await ui.ImageDescriptor.encoded(data);
    final w = image.width, h = image.height;
    image.dispose();
    data.dispose();
    if (square && (w - h).abs() > w * .02) return 'This image is $w by $h pixels. Crop it to a square first.';
    if (w < side || h < side) return 'This image is $w by $h pixels. It must be at least $side by $side.';
  } catch (_) {
    return 'This image could not be opened.';
  }
  return null;
}
