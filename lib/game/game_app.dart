import 'package:flutter/material.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

import 'boot/game_boot.dart';
import 'boot/game_session.dart';
import 'flow/game_flow_plugin.dart';
import 'flow/level_flow.dart';
import 'state/game_signals.dart';
import 'ui/game_ui.dart';

/// The shipped game: engine, level, and the game's screens.
///
/// There is no HUD written here. The HUD, the menus and the completion
/// banner are screens in `assets/ui/` (listed in `screens.json`), authored
/// in the editor's Interface window and drawn over the game by
/// `just_ui_editor` — this file only says what they may read and what their
/// buttons do.
///
/// Shared by both entry points. `lib/main.dart` uses it alone;
/// `lib/main_editor.dart` boots the same world and hands it to the editor —
/// so what you author is literally what ships.
class GameApp extends StatefulWidget {
  const GameApp({super.key});

  @override
  State<GameApp> createState() => _GameAppState();
}

class _GameAppState extends State<GameApp> {
  Engine? _engine;
  GameSession? _session;
  GameSignals? _signals;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final engine = await GameBoot.boot();
    // The instance GameBoot registered, not a second one: anything else that
    // resolves GameSignals must see the same HUD state as the session.
    final signals = JustDi.get<GameSignals>();
    final session = GameSession(engine: engine, signals: signals);
    // The first level in scenes.json.
    await session.start();
    final flow = LevelFlow(session: session);

    // What the screens may read, do and place. Registered before the first
    // frame, so a text that reads {coins} has something to read.
    GameUi.register(
      engine: engine,
      signals: signals,
      onRestart: flow.restart,
      onPaused: (paused) => paused ? engine.pause() : engine.resume(),
      onDropLostPlayer: session.dropLostPlayer,
      onNextLevel: flow.nextLevel,
    );
    // Every screen in assets/ui/screens.json, built once and kept across
    // levels; the HUD opens by itself.
    await JustGameUi.install(engine);

    // Pausing and resuming, through the pause action — Escape, Start, the
    // on-screen II — not a key handler: see GameFlowPlugin.
    await engine.plugins.register(GameFlowPlugin(session: session));

    engine.start();

    if (!mounted) {
      // Gone while it booted: nothing will dispose them later.
      session.dispose();
      await engine.dispose();
      return;
    }
    setState(() {
      _engine = engine;
      _signals = signals;
      _session = session;
    });
  }

  @override
  void dispose() {
    _session?.dispose();
    _signals?.dispose();
    _engine?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine;
    final signals = _signals;
    if (engine == null || signals == null) {
      return const ColoredBox(
        color: Color(0xFF1A1A2E),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // The screens draw themselves over the game: JustGameUi.install put
    // them on the engine's layers.
    return GameWidget(engine: engine, showFPS: true);
  }
}
