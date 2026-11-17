// Just 2D Platformer Template — the shipped entry point.
//
// Deliberately does NOT import just_game_engine_editor. The editor is a
// developer tool; keeping it out of this file's import graph is what
// guarantees none of it can reach a release build.
//
// To author levels instead, run the other entry point:
//
//     flutter run -t lib/main_editor.dart -d windows

import 'package:flutter/material.dart';

import 'game/game_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Just2DPlatformerTemplate());
}

/// Application shell.
class Just2DPlatformerTemplate extends StatelessWidget {
  const Just2DPlatformerTemplate({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Just 2D Platformer Template',
      debugShowCheckedModeBanner: false,
      home: Scaffold(backgroundColor: Color(0xFF1A1A2E), body: GameApp()),
    );
  }
}
