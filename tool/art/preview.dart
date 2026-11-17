// Writes enlarged previews of drawn art to build/preview/, on a checker
// so transparent pixels show: for looking at art while drawing it.

import 'dart:io';

import 'pixel_kit.dart';

/// Writes [frames] side by side, [scale] times the size, to
/// build/preview/[name].png.
void preview(String name, List<Px> frames, {int scale = 6, int gap = 2}) {
  final w = frames.fold<int>(0, (s, f) => s + f.width + gap) + gap;
  final h = frames.fold<int>(0, (s, f) => f.height > s ? f.height : s) + gap * 2;
  final sheet = Px(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      sheet.set(x, y, ((x ~/ 2) + (y ~/ 2)).isEven ? 0xFFB8C0CC : 0xFFD8DEE6);
    }
  }
  var x = gap;
  for (final f in frames) {
    sheet.paste(f, x, gap);
    x += f.width + gap;
  }
  Directory('build/preview').createSync(recursive: true);
  File('build/preview/$name.png')
      .writeAsBytesSync(PngEncoder.encode(sheet.scaled(scale)));
}
