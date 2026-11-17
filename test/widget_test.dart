// Smoke test for the shipped entry point.
//
// Deliberately does not drive the engine: booting it here would pull in the
// native physics backend, audio and asset plugins, none of which exist in a
// widget test. What this proves is that the app shell builds and shows the
// loading state without throwing — which is exactly the part a stale template
// test used to get wrong.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_2d_platformer_template/main.dart';

void main() {
  testWidgets('app shell builds and shows a loading state', (tester) async {
    await tester.pumpWidget(const Just2DPlatformerTemplate());

    // One pump only: GameApp boots the engine asynchronously, and pumping to
    // settle would wait on a future that cannot complete in this environment.
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
