// flutter test tool/art/preview_test.dart — previews of the art in progress.

import 'package:flutter_test/flutter_test.dart';

import 'creatures.dart';
import 'pip.dart';
import 'props.dart';
import 'pixel_kit.dart';
import 'preview.dart';

void main() {
  test('pip', () {
    for (final e in pipClips.entries) {
      preview('pip_${e.key}', [for (final p in e.value.$1) drawPip(p)]);
    }
    preview('pip_roll', pipRoll());
  });
  test('creatures', () {
    preview('slimes', [...slimeHop(greenSlime), ...slimeHop(emberSlime, angry: true)]);
    preview('bat', batFlap());
    preview('coin', [...coinSpin(), drawGem()]);
  });
  test('props', () {
    preview('props_a', [
      drawCheckpoint(null),
      drawCheckpoint(0),
      drawCheckpoint(1),
      drawLantern(),
      drawCrystals(),
      drawCrystals(pink: true),
      drawSign(),
      drawCrate(),
      drawMushroomPad(),
    ]);
    preview('props_b', [drawShrine(), drawPortal(0), drawPortal(1), drawStatue(), drawPillar(48), drawPillar(28, broken: true)]);
    preview('props_c', [drawWoodPlatform(), drawStonePlatform(), drawBridgePlank(), drawSwing(), drawPaddle()]);
    preview('props_d', [drawWheel(), drawTree(), drawBush(), drawWaterfall(), drawLog()], scale: 4);
    expect(Px(1, 1).width, 1);
  });
}
