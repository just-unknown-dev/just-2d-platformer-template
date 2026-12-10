# Just 2D Platformer Template

A 2D platformer starting point for `just_game_engine`, with a level editor — and two levels, in pixel art, that show what the engine's 2D side does:

- **Mossfall Ruins** (`platformer_2d`): Pip the fox runs from a meadow, over a river and a mill, through a crystal cave, past the ruins' stone guardians to a shrine on the summit.
- **Tidewrack Cove** (`cove_2d`): a sea cove at sunset whose life is on 2-D skeletons — crabs, tentacles, kelp, jellyfish, a dock crane, gulls and a lighthouse keeper — from the shore, over the docks and through the tide caves to the lighthouse.

The game opens straight into the first level. A finished level offers Play again and Next level (shown while `scenes.json` lists another). Up to four play together.

Its 3D sibling is `just_3d_platformer_template`: a 2.5D side-scroller with the engine's default character on the same engine.

Every picture, tile, sound and level here is made by a tool in `tool/` and written as the editor would save it, so all of it opens in the editor to change — and a tool run again starts it over.

## Running it

```bash
just game run                            # the game
just game run --editor                   # the game with the level editor
just game build windows                  # a release build, checked to hold no editor
just check                               # release safety, saved formats, the store's files
```

`just` is the project's own tool (just_core_cli, pinned in dev_dependencies, with the game commands from just_game_engine_cli; `ju` is the same tool, for machines where `just` is another program). Without it, `flutter run` and `flutter run -t lib/main_editor.dart` do the same.

Two entry points, one world. Both boot through `GameBoot`, so a level you author is the level that ships.

Levels are plain JSON in `assets/scenes/`, listed in `assets/scenes/scenes.json`. The game loads them through the engine's `SceneLoader`. There's no generated code, and a release build contains no editor code at all:

- `lib/main.dart` never imports the editor (`test/release_imports_test.dart` walks its imports).
- `lib/main_editor.dart` is the game in a profile or release build: its `main` is one constant `if (kDebugMode)`, so the compiler drops the editor branch (`test/main_editor_release_gate_test.dart` keeps it that shape).
- The editor packages are dev dependencies, so a Windows or Linux release build leaves out the native plugins only they bring (macOS links them regardless — flutter/flutter#163874).
- `just game build windows` builds and then checks the build itself (`--editor-entry` for lib/main_editor.dart). By hand, right after building:

  ```bash
  flutter build windows --release
  dart run tool/check_release_build.dart --platform windows
  ```

### Hot reload and hot restart

The editor runs in a debug build, so **r** and **R** work on it. A hot reload brings the editor up to the code as it now is: the modules' tools, docks and prefabs, a field added to a component (in the inspector, and in what is saved), the interface's bindings and widgets, a system or spawner added to `GameBoot`, a module added to `EditorWiring.modules`. What `main` hands the editor goes through `lib/editor/editor_wiring.dart`, which the editor runs again after each reload. A hot restart starts afresh; the physics, audio and gamepad plugins start clean with it. Still a hot restart: a changed argument of a system or module already running, taking away an interface binding, and `GameBoot.config` other than its extensions.

The editor is desktop-only by design: it saves scenes through `dart:io` relative to the working directory, so run it from the project root.

## The levels

### Mossfall Ruins

`assets/scenes/platformer_2d.scene.json`, listed in `scenes.json`. Pip double-jumps (the second jump rolls) and stomps. The level, part by part:

| Part | What it shows |
|---|---|
| The meadow | Ground painted from blob terrain tiles (the editor's Terrain tool paints with them), slopes, one-way planks, a spring, spikes; slimes that patrol and slimes that chase; crates; parallax mountains, hills, forest and clouds; pollen and falling leaves |
| The river and the mill | A rope bridge of planks on hinge joints that sags as you cross; animated water with a wave material; a waterwheel turned by a hinge motor, its paddles platforms riding round it; a waterfall whose picture a scroll material moves; spray and mist; a whirr heard where the wheel is; a seesaw |
| The crystal cave | The daylight dims as you go in (a timeline on the scene's Lighting 2D, started by a trigger, played back on the way out); rock and wall with normal maps, lit by crystals and lanterns that cast shadows; a crumbling bridge over spikes, stalactites, bats, bounce mushrooms; a cavern the camera pulls back to show (a camera zone); a lift; drips and fireflies |
| The ruins | Stone golems on 2-D skeletons (Rig Studio's `.skeleton2d.json`): they walk with their feet set on the ground, their moss swings on spring bones, they slam the ground (the camera shakes) and fall limp as ragdolls when stomped; stone platforms round a looped path; a temple with crumbling bricks and torches |
| The summit | Swings on ropes (distance joints) over a chasm; the evening comes on (a timeline warming the ambient light); the shrine — a cut to it as you arrive (a timeline's camera shot), its portal glowing, the goal |

Also: checkpoint lanterns that light as you reach them, gems that bob (a timeline) and glint (a shine material), coins and enemies placed as **prefabs** (`assets/prefabs/`), named collision layers, a screen vignette (a screen material), particles saved in the level (the template's `AmbientParticles2DComponent`) and bursts for pickups, stomps and the goal, a tile map kept in a file of its own (`assets/maps/platformer_2d.map.json`), and one camera that frames every player.

### Making it again

```bash
flutter test tool/make_2d_tilesets.dart   # the meadow, cave and ruins tilesets, the cave's normal map
flutter test tool/make_2d_sprites.dart    # Pip, creatures, props, backdrops, the golem's skeleton, animators
flutter test tool/make_2d_level.dart      # the level, its tile map, materials, timelines, prefabs
dart run tool/make_sounds.dart            # the sounds
flutter test tool/art/preview_test.dart   # enlarged previews of the art, in build/preview/
flutter test integration_test/level_shots_test.dart -d windows   # screenshots of the level, in build/shots/
```

The art is drawn in code (`tool/art/`: a pixel kit with the palette, then Pip, the creatures, the props, the tilesets, the backdrops and the golem). A level tool overwrites its scene: edit the scene in the editor, or change the tool and run it again — not both.

### Tidewrack Cove

`assets/scenes/cove_2d.scene.json`, second in `scenes.json`. Its creatures and machines are 2-D skeletons (`assets/skeletons/`, open any in Rig Studio), each showing part of what bones do:

| Part | What it shows |
|---|---|
| The shore | The lighthouse keeper: a **look-at** turns its head to Pip, a light rides its lantern bone in a **socket**, the flame is a **flip-book** part. Rockclaw crabs on the rocks: **foot placement** sets their legs on the slopes (left and right legs bend opposite ways, so the right feet are placed by a child entity), **skins** make some blue (`skin: 'default, blue'` wears both), their claws are **hitboxes** the snip clip shows only as they snap shut, and a stomped crab falls limp as a **ragdoll**. A tidepool tentacle — a **bendable mesh** on eight bones — that a **chain IK** curls toward Pip as they come near (its weight is the `playerNear` binding), its tip a hitbox; kelp swaying |
| The docks | A crane whose arm is a **two-bone IK**: it follows the cargo platform it carries over the water. A ferry raft whose lanterns hang on **spring bones** and swing as it starts and stops. Gulls on the posts watching Pip (look-at) |
| The tide caves | The light dims; tentacles under a ledge; a pit of urchins crossed on glowing jellyfish — bouncy platforms whose mesh tentacles trail on spring bones as they bob; a camera zone that pulls back to show them |
| The lighthouse cliff | Crabs on the climb, the evening coming on, the lighthouse and its lamp, the goal |

The game side is small: `lib/game/enemies/skeleton_hitbox_system.dart` hurts a player inside any box part a skeleton shows now, and `GameExtension` adds the `playerNear` animator binding. Making it again:

```bash
flutter test tool/make_cove_tilesets.dart   # the shore tileset
flutter test tool/make_cove_sprites.dart    # the skeletons, their atlases and animators, the props and backdrops
flutter test tool/make_cove_level.dart      # the level and its tile map (uses the first level's materials and prefabs)
flutter test tool/art/cove_rig_preview_test.dart   # the skeletons posed, in build/preview/
flutter test integration_test/cove_shots_test.dart -d windows   # screenshots of the cove, in build/shots/
```

The skeletons are drawn and rigged in `tool/art/cove/` with `tool/art/rig_kit.dart` (parts, atlases, bendable strips, hitboxes, keys). A Skeleton2DComponent's `scale` is skeleton pixels per world unit: both levels use 0.5, two world units to an art pixel.

## The Level Designer

The editor opens on launch, with its status panel; **F1** hides it to see the game alone. The play controls sit top-left, and the map icon there opens the Level Designer. The designer works for any 2D game with its own generic palette (shapes, solids, triggers, cameras, spawn points). The editor's module list adds the platformer on top: `PlatformerModule`, in `EditorWiring.modules` (`lib/editor/editor_wiring.dart`).

At the top right of the level, a column of All, Move, Scale and Rotate (Q, W, E, R) is the select tool; the tool strip hangs below it, grouping the other tools under SELECT, SHAPES, TILES and MEASURE, with each tool's key on its button. The settings of the tool in hand (paint mode, brush size, the layer being painted, and where a prefab will go) are at the left of the status bar along the bottom.

| Tool | |
|---|---|
| **All, Move, Scale, Rotate** (Q, W, E, R) | The select tool: marquee, drag to move, **Alt+drag to copy**. Moving or turning an entity takes what is under it along. Each shows its own gizmo on the selection (see below). A marquee never picks the Level Map itself; double-click empty ground to select it |
| **Path** (K) | Edit a moving platform's route (from the platformer kit) |
| **Track** | Edit a dolly camera's track |
| **Draw** (B) | Drag out the active prefab, sized to the drag |
| **Paint** (P) | Brush (1×1, 3×3, 5×5), rectangle, eraser, and **bucket fill** of an enclosed region |
| **Sample** (I) | Click any entity to draw and paint copies of it, exactly as it is now |
| **Stamp, Fill, Terrain, Erase, Select tiles** (S, G, T, D, V) | Paint the Level Map's tiles — see [The Level Map](#the-level-map) |
| **Measure** (M) | Distance in world units: is that gap jumpable? |

**All, Move, Scale, Rotate (Q, W, E, R).** A floating column at the top right of the viewport — in the editor and the Level Designer alike — picks which gizmo the selection shows. All, where it starts, is the gizmo as it always was: in the editor the arrows, the squares on them, the corners and the arc; in the designer the handles on the bounds and the knob above. Move: drag an arrow to move along it, the square to move freely. Scale: in the designer, the eight handles on the selection's bounds resize it (Shift keeps the shape, Alt resizes about the centre); in the editor, the axis handles and corners change its scale. Rotate: drag the ring, in 15° steps while snapping; a click on the ring that turns nothing picks what is under it. Dragging the body still moves it in every mode. In the designer they are the select tool, so a key or a click also picks that up, and the button is lit only while it is in hand. A level map only moves; a piece cut from one also turns, its tiles a quarter at a time; tiles picked with Select tiles move and turn a quarter at a time. What the selection cannot take is greyed out. The column is hidden during a play-test.

| Keys | |
|---|---|
| Arrows / Shift+arrows | Nudge a grid step / one unit. A run of nudges is one undo |
| Z / Shift+Z | Rotate a quarter turn |
| X / Y | Flip horizontally / vertically |
| F / Shift+F | Frame the selection / the whole level |
| Ctrl+1–9, then 1–9 | Save a view, return to it |
| H / Shift+H / Alt+H | Hide / isolate / show everything (editor only) |
| L / Alt+L | Lock against picking / unlock everything |
| W / E / R | Move / Scale / Rotate gizmo |
| Shift+R | Replace the selection with the active prefab |
| [ and ] | Brush size |
| Ctrl+Z, Ctrl+Y, Ctrl+D, Del, Ctrl+S | Undo, redo, duplicate, delete, save |

Middle-drag pans and the wheel zooms. While dragging, **Shift** constrains to one axis and **Ctrl** suspends snapping.

Snapping lines up **edges**, not centres. Edges snap first to other entities and to ruler guides, with alignment lines and gap readouts as you drag, and then to the grid. Drag a guide out of a ruler, and drag it back to remove it. Guides and saved views are stored with the scene.

**Play** runs the real game on the level and **Stop** puts every entity back exactly as it was, so a play-test never changes the level. Saving during Play saves the level as authored.

Painting merges cells into as few rectangles as possible before creating anything. Without that, a modest painted area becomes hundreds of static bodies. Everything you draw, paint or drop while designing is an entity under the **Level Map**, on one of its layers, so the scene tree keeps the level's pieces folded under the map rather than spread across the top level.

Along the bottom of the window, from the bottom up, are the status strip, any dock panel that is open, and the designer's status bar with the tool's settings, snapping, the grid and the overlay switches. The side panel has PREFABS (while a select or shape tool is in hand), TILESET (while a tile tool is) and **LAYERS**. LAYERS is one list of the level by depth, front first. Under each depth are the Level Map's layers, each with how many entities are on it and a button to move the selection onto it, and the entities at that depth that are on no map layer; its **+** adds a map layer at that depth.

## The docks

The editor takes its space from the game rather than covering it: open the dock panel and the game is laid out above it, so nothing is ever hidden behind a panel. The canvas genuinely shrinks, so the camera frames what fits in the space that is left — a play-test in a tall dock sees a wider, shorter view than the shipped game.

Along the foot of the editor — while designing a level too — is a panel of tabs, above a one-line status bar (scene, errors, FPS, selection). **F2** — or a click anywhere on the status bar, or Ctrl+` — shows or hides it; drag its top edge to resize, double-click the edge to reset; the header maximises it or pops a dock out into a floating window, so two can show at once. What is open, the tab order and each dock's filters are remembered.

| Dock | Key | For |
|---|---|---|
| Console | Ctrl+Shift+C | The log: search or `/regex/`, levels, pause, copy, export — and a command line for editor commands |
| Assets | Ctrl+Shift+A | Browse `assets/` with thumbnails; rename, duplicate, delete (to `.editor_trash/`, with Restore); find what uses a file; drag an image into the level |
| Timeline | Ctrl+Shift+T | Clips and transform keyframes: snap, record, copy/paste, easing, loop range |
| Profiler | Ctrl+Shift+P | Frame times against a budget; click a frame for its per-system cost |
| World | Ctrl+Shift+W | Entities, systems (click to switch one off) and components as tables |
| Problems | | Missing files, broken references, animator clips that do not exist |
| Search | Ctrl+Shift+F | `enemy`, `Health.maxHealth < 3`, `transform.x >= 100` |
| History, Animator | `+` menu | The undo stack as a list; an animator's state and parameters, live |

## Sprites and animation

The editor has a sprite editor built in — the **Sprite Studio**, the brush button on the play toolbar, or *Edit in Sprite Studio* on an image in the Assets dock. Draw with layers and frames, tag runs of frames as clips (`idle`, `run`), and save: the project (`.jsprite`), the sheet (`.png`) and the atlas (`.json`) land side by side in `assets/sprites/`, and the level shows the new sheet at once. It also opens `.aseprite` files and exports GIFs.

An **animator graph** (`.animator.json`, edited as nodes and arrows in the **Animator** — *Edit in Animator* on the file in the Assets dock) decides which clip plays. Its parameters can be bound to the character — speed, vertical velocity, whether it is on the ground — so the player here animates with no animation code at all: see `spawnPlayer` in `lib/game/boot/game_boot.dart`, which names an atlas and a graph and nothing else. Press Play with the graph open and the state the player is in lights up.

Pip, the player, is drawn by `tool/art/pip.dart` (run `tool/make_2d_sprites.dart`). Open `assets/sprites/pip.jsprite` and make it yours; its graph is `assets/animators/pip.animator.json`. The studio's README (`plugins/just_sprite_editor` in the workspace, `JustGameEngine/just_game_engine_workspace`) has the shortcuts and the formats.

## Timelines

A **timeline** animates anything on one clock: any component field, sprite clips, events, camera shots, sounds, switching entities on and off, and other timelines. It is a `.timeline.json` under `assets/timelines/` — or lives inside the **Timeline Player** component that plays it — and its tracks are bound to *Self*, an entity's name or a tag, so one file opens every door. `assets/timelines/gem_bob.timeline.json` is a sample: give any entity a Timeline Player pointing at it, tick *Play on Start*, and it bobs from wherever it stands.

Open the **Timeline** dock (Ctrl+Shift+T) with an entity selected, or double click a timeline in Assets. Scrubbing previews in the viewport without touching the scene. Get about a long one with the scroll bar under the sheet, a sideways wheel or trackpad swipe, Shift+wheel, or a middle-button drag; Ctrl+wheel zooms about the pointer and **F** fits the whole thing.

**Length** in the dock's header is how long the timeline is; it counts in frames when the ruler does. You can also drag the end itself: hover where the sheet goes dark — on the ruler or across the tracks — and drag to make the timeline longer or shorter. Keys past a shortened end are kept, so nothing is lost by pulling it in too far.

An entity can play only part of a timeline. The header shows `Plays to 30` for whatever entity owns the open timeline: type how far it plays, or drag the grips on the ruler — the part never played is dimmed — and the cross gives the whole timeline back. It is stored on the Timeline Player (*Play from* and *Play to* in the inspector), so two entities can play different stretches of the same file.

Shift-drag on the ruler, or `[` and `]`, marks a **work range** instead: a stretch to loop over while you work on it. It is the editor's own and is not saved — the ruler's menu hands it to the player when you want it to be. Turn on **Record** (R) and move things, or press the diamond beside a field in the inspector, to key it; **Tab** switches to the curve editor. Start a timeline with *Play on Start*, a **Timeline Trigger** volume, an animator state, a signal (`engine.context.signals.emit('name')`), or from code:

```dart
entity.getComponent<TimelinePlayerComponent>()!.play();
world.systems.whereType<TimelineSystem>().first.events.listen((e) { … });
```

## Sound

Every sound is made by `dart run tool/make_sounds.dart`, in the style of an old games console, into `assets/audio/`: change the tool and run it again to change them.

- **The play's sounds** come from `GameAudioSystem` (`lib/game/audio/game_audio.dart`): a jump, a jump in the air, a landing as loud as the fall, steps while running, a hurt, a fall out of the level and the level's fanfare are heard flat; a coin taken, an enemy stomped, a platform crumbling, a checkpoint and balls bouncing (as hard as they hit) are heard **where they happen**.
- **Where is heard from where**: the level has no Audio Listener, so the camera hears — a sound at the right of the screen plays on the right, and fades the further off it is. Distances are in pixels (`GameAudioSystem.world2D`: full within 250, silent past 2000).
- **platformer_2d** streams the music (the `Music` entity's Audio Stream), and the waterwheel whirrs where it is: a 3D Audio Source in pixels, so it pans across the screen as you pass.
- **In the editor**, sound plays only in a play-test, and stops with it. *Add → Audio* places a sound or a listener; dropping a `.wav` from Assets makes a looping source of it. An Audio Source's *3D* turns on its range, fade, doppler and muffling.

## Materials and lighting

- **2D materials** (`assets/materials/*.material2d.json`) draw a sprite, a shape or a Level Map layer through effects you switch on — colour (tint, flash, palette swap, gradient map), edges (outline, glow, drop shadow), motion (wave, scroll, dissolve, shine) and light (a normal map, a glow of its own) — or the whole frame (an old screen, chunky pixels, a colour grade, a vignette). Open one in the editor's **Material window**: it draws a sample sprite, the selected sprite or a row of tiles the way the game will, lit by a light you drag, and the open scene shows your edits as you make them.
- **A hit flashes the player white**: they are drawn through `assets/materials/hit_flash.material2d.json`, and `HitFlashSystem` (`lib/game/fx/hit_flash.dart`) turns its flash up when they are hurt and fades it out.
- **2D lighting**: *Add → Lighting* places Scene lighting (which turns it on, with an ambient light), point lights and spot lights; a shape or a Level Map layer that **casts shadows** stops them. A normal map shades a sprite by where the light is; **Shift+L** shows the scene unlit while you work.
- **The crystal cave** in `platformer_2d` puts it together: its rock is drawn through `cave_rock.material2d.json` (a normal map laid out like the tileset) and casts shadows, its back wall has a normal map of its own, crystals glow (`crystal.material2d.json`: emissive and glow) and light the cave in their colour, lanterns cast shadows, and a timeline turns the ambient light down as you enter.
- **Materials elsewhere**: the river sways (wave), the waterfall flows (scroll), gems glint (shine), the portal ripples and glows, the golems are outlined, a hit flashes the player — and a screen material puts a vignette over the whole view.
- **2-D skeletons**: the ruins' golems (`assets/skeletons/golem.skeleton2d.json`, open it in Rig Studio) walk by speed, slam on their upper body only (a masked animator layer), flinch (an additive one), keep their feet on the ground (Foot Placement 2D), swing their moss (Spring Bones 2D), and go limp as ragdolls when stomped (`lib/game/enemies/skeleton_enemies.dart`).

## The Level Map

`platformer_2d`'s ground is its **Level Map**: the one entity in a scene that holds the level's tiles, with the rest of the level placed under it. You never place it. The first tile you paint, thing you place or tileset you drop makes it (so does *Create Level Map* in LAYERS or TILESET), and one Ctrl+Z takes it away with what was drawn. Double-click *Level Map* in the scene tree to paint it: the designer opens with the Stamp in hand. The tree also lists the map's layers under it, front first, and under each layer the entities on it.

The TILESET panel is one list, a section per tileset. The engine's built-in **Basic shapes** always come first: blocks, halves, quarters, a one-way plank, slopes, rounded corners, a circle, a triangle and a diamond, 32 px each and colliding as drawn. Picking one adds that tileset to the map, and makes the map if there is none. Add your own tileset (drop a `.tileset.json` on the viewport, or the **+** in the TILESET panel) and paint:

| Key | Tool |
|---|---|
| **S** | Stamp — paint the tiles picked in the Tileset panel. Drag across tiles there for a block, Ctrl+click for a random mix |
| **G** | Fill — the connected run of a tile; G again for a rectangle, again for an ellipse |
| **T** | Terrain — paint ground, water, a road; the tiles around are chosen so they join |
| **D** | Erase — `[` and `]` for a wider eraser |
| **V** | Select tiles — a box, the connected tiles, or every cell of a tile (V again). Drag to move, or use the Move gizmo's arrows (W) or the Rotate ring (R, quarter turns). Ctrl+C / Ctrl+X / Delete, Ctrl+V pastes into the stamp, Enter cuts them out into an entity |

In any tile tool, right-drag picks tiles up off the map into the brush, and X / Y mirror it, Z turns it. Every stroke is one Ctrl+Z. The layer being painted, Random, the fill shape, the eraser's size and the select mode are at the left of the status bar.

Tiles collide as their **tileset** says: open a `.tileset.json` (or *Create tileset from this image* on a PNG in Assets) in the **Tileset Editor** to give tiles collision — solid, one-way, and the kit's `hazard`, `bouncy` and `crumbling`, each with ready-made shapes including slopes — animation, properties, and terrain sets. Switch on *Tiles on this layer collide* in LAYERS for a layer's tiles to stop things; the game builds the bodies, merged into long boxes so nothing catches on the seams.

**What goes on the map.** Draw (B) or Paint (P) any prefab — a Rectangle, Circle, Sprite, Text or Solid, the kit's platforms, hazards, coins, enemies, the spawn point — and it becomes an entity under the Level Map, on its layer at the depth you are placing at: the layer you are painting if it is at that depth, else the frontmost one there, else a new layer named after the depth. A Decoration always goes to the background. The status bar says where, e.g. `→ Level Map ▸ Ground`. A locked or hidden layer refuses. An entity on a map layer draws just above that layer's tiles and hides and locks with it. An image dropped on the level while the designer is open goes on the map the same way. Move entities between layers by dragging them onto a layer's row in the scene tree, or with *Move the selection onto this map layer* in LAYERS.

**Tiles as an entity.** Select tiles with **V** and press Enter (or *Make entity* in the status bar, right-click → *Make the N tiles an entity*, or *Make them an entity* on the inspector's card for the selected tiles). They are cut out of their layer into a new entity under the map, `Tiles_N`, a small map of its own on the same layer, and draw and collide exactly where they were. It is refused on a locked layer or one with parallax. Moving such a piece while the game runs (a moving platform made of tiles) is not supported yet.

A map lives in the scene until *Move to a file…* in its inspector makes it a `.map.json` under `assets/maps/`; both save with Ctrl+S. Older `.tilemap.json` files still load. A scene has one map. Dropping a `.map.json` on the level makes it the Level Map, or replaces an empty one, and is refused when the scene's map already has something on it (as is importing a Tiled map into the scene). Maps can be orthogonal, isometric, staggered or hexagonal (the gear in LAYERS). Tiled's files come and go: import a `.tmx` / `.tmj` from Assets (each object group becomes a layer of the map, and each object an entity on it: the kit's prefab when its class names one — `PlayerSpawn`, `Coin`, `Enemy`… — else a plain entity), convert a `.tsx`, or *Export for Tiled…* any map. The export holds the tiles and tilesets only, not the entities on the map.

The level's tilesets — `meadow`, `cave` and `ruins` in `assets/tilesets/` — are drawn by `flutter test tool/make_2d_tilesets.dart`. Each is a blob terrain (47 tiles, every way a cell's neighbours can look, set up for the Terrain tool) beside its slopes, one-way ledges, spikes, springs, crumbling ground, animated water and decor. The level's map is a file of its own, `assets/maps/platformer_2d.map.json`.

## Controls and players

The controls are a file, `assets/input/game.input.json`, not code. The game runs it with `just_inputs`, the engine's input core. You edit it in the Input Actions editor (`just_input_editor`, added to the editor in `lib/main_editor.dart`). Open it with the **pad** button on the play toolbar (beside the sprite brush) or "Edit input actions" in the Assets dock:

- **Maps** on the left: `player` while playing, `ui` for menus; the tick says which are on at start.
- **Actions** in the middle, each with its **bindings** — a key, a button, a stick, WASD as one composite, Shift + E as another. Right-click for more.
- **Properties** on the right: *Pick* a control from the list (Escape included), or *Listen* and press it; interactions (hold, tap, double tap) and processors (dead zones, invert, scale); which schemes a binding is in.
- **Below:** a keyboard and a gamepad with every binding on them (click a key to bind it), a phone to lay the on-screen stick and buttons out on, and a **live test** to try it all — as edited, before saving.

Saving puts the new controls into the running game at once, Play or no Play.

**Up to four players.** Player 1 is whoever plays first. Anyone else holds Start (or Enter) on a pad nobody is using and comes in at the checkpoint; a quick press on a free pad while playing alone just switches player 1 to it. One camera frames everyone (the `Players` group), a player who dies comes back alone, and the first to the goal wins. Unplug a pad and the game waits for it — or plays on without them.

**Players rebind their own controls** from Pause → Controls; their choices are saved per player, apart from the file.

`lib/game/input/game_input.dart` loads the file; `GameActions` names what the game reads. The rules for joining and the Pause flow are in `lib/game/boot/game_session.dart` and `lib/game/flow/game_flow_plugin.dart`. The screens all this uses (the HUD's player cards, Pause, Controls, the lost-controller prompt and Complete) are files in `assets/ui/`. See [In-game UI](#in-game-ui).

## In-game UI

The HUD and the menus are **not written in Dart**. Each one is a screen, a file in `assets/ui/`, drawn by real Flutter widgets: a text field is a `TextField`, a list scrolls with the platform's physics, and a button is a button. Screens belong to the game, not to a level. They are built once, when the game starts, and stay when a level loads or restarts.

| File in `assets/ui/` | Screen |
|---|---|
| `hud.ui.json` | **Hud**, a layer that starts open: a card per player, two by two in the top left (a free seat says how to join), the coins and the time at the top centre, and the touch controls on phones and tablets. The top right is left to the touch controls' pause button |
| `pause.ui.json` | **Pause**: the coins and time so far, then Resume (`ui.back`), Controls (`ui.push Controls`) and Restart (`custom:restart`) |
| `controls.ui.json` | **Controls**: the `player` map's bindings of whoever paused, each one rebindable, a tab for each other player, Reset to defaults (`custom:controls_reset`) and Back |
| `device_lost.ui.json` | **DeviceLost**: whose controller went (`{lostPlayerName}`), how to carry on, and Play on without them (`custom:drop_lost_player`). It shows over every other screen. Back does not close it: it goes when the controller comes back or the others play on |
| `complete.ui.json` | **Complete**: who reached the goal (`{winnerName}`), the coins, time and deaths, then Play again (`custom:restart`) and Next level (`custom:next_level`), which shows only while `scenes.json` lists more than one level (the session shows or hides `CompleteNext` as the screen opens). Back does not close it |

`assets/ui/screens.json` is the list the game loads. It says which screens start open (the HUD) and names the theme, `default.uitheme.json`. A level scene holds no screens.

Each screen is laid out at 1280 × 720 and scaled to `fit`, so it keeps its proportions from a phone to a desktop. The menus are centred cards in the theme's `surface`, with the `title` role for their titles and `primary` for the button that matters. Each opens with that button focused (Resume, Back, Play on without them, Play again), ringed in the theme's `primary`, so the arrow keys, Enter and Escape, or a pad's d-pad or stick, A and B, work it with no pointer. Escape and B close Pause and Controls; DeviceLost and Complete have *Closes on Back* off, so only their own button, or the game, closes them. The order they stack in is each canvas's *Order*: Pause 10, Controls 20, Complete 30, DeviceLost 100.

**Editing them.** Open the **Interface** editor from its toolbar button, with Ctrl+Shift+U, or by opening a `.ui.json` from the Assets dock. The left column has the screens, the open screen's hierarchy, and a palette: Panels, Rows, Columns, Stacks, Wraps, Grids and Scrolls to arrange things, and Text, Buttons, Images, Progress bars, Toggles, Sliders, Text fields, Dropdowns and Spacers to go inside them. The middle column shows the screen in a device frame of the size you pick, drawn by the same widgets the game uses. Drag to move, pull a handle to resize, and things snap to edges, centres and guides. Every drag is one undo step. In **Preview** the buttons press, and the strip below says what they would have done. The inspector and the theme are in the right column. Each screen saves on its own (Ctrl+S). The package README (`plugins/just_ui_editor` in the workspace) lists every tool and key.

During a play-test the game's screens show over the viewport, as the game would show them. When the play-test stops, they are hidden again.

A level saved before screens had files of their own still holds its canvases, and the game never shows them. *Move screens out of the level* fixes that. It is an editor command, and also a right-click on a canvas in the scene tree. It writes each canvas to `assets/ui/` and adds it to the list.

**Where things sit.** A *canvas* is the root of a screen: it has a design size and a scale mode (Unity's canvas scaler — `fit` keeps a HUD looking the same on every screen). A *slot* says how a child sits in its parent: **anchored** to a corner, an edge or stretched across it, with an offset and a size; or **in the flow**, laid out by a Row or Column with a flex, exactly as Flutter does it.

**What text says.** A text may be written out, read from the game, or looked up in the current language:

```
Coins: {coins}          a value the game registered
{time:mm:ss}            with a format — also n0, 0.00, %0
{self.health}           read from the entity the text belongs to
@hud.coins              a key, resolved in the current language
Press [b]Space[/b]      tags: b i color size font icon wave shake rainbow
```

**What buttons do.** A file cannot save a Dart closure, so a button saves what to do by name: `scene.load`, `timeline.play`, `ui.push`, `ui.back`, `game.pause`, `audio.play`, `signal`, or `custom:<name>` for something the game registered. The inspector lists them all.

**What the game offers.** One file wires the game to its screens: `lib/game/ui/game_ui.dart`. It has three parts, each registered on the engine (every engine has its own, reached with `X.of(engine.context)`):

```dart
// registerBindings: what the screens may read
UiBindings.of(engine.context).register('coins', () => signals.collected.value);
// registerActions: what their buttons may do
UiActions.of(engine.context).register('restart', (_) => restart());
// registerWidgets: what the game brings for them to place
UiWidgets.of(engine.context).register(UiWidgetDefinition(
  id: 'touch_controls',
  label: 'Touch controls',
  build: (context) => TouchControls(engine: engine),
  props: [UiWidgetProp('jumpLabel', 'Jump label', UiPropKind.text)],
));
```

The game calls all three, through `GameUi.register` in `lib/game/game_app.dart`. `lib/main_editor.dart` calls only `registerBindings` and `registerWidgets`. That lets the editor draw the screens as the game does and offer their names. The actions stay out, because in the editor a button says what it would do rather than doing it.

The widgets are the seam worth knowing about: **a widget your game writes can be placed from the editor like any built-in**, with its own fields in the inspector, and is saved in the screen. The template's on-screen touch controls, player cards and controls list are exactly that, and nothing else about them is special.

The Problems dock checks every screen on the list. An action nothing implements, a binding nothing offers, a widget this build does not have, a button that does nothing, and a screen with nothing to focus each get a line there.

**Pages and layers.** A canvas marked *Is a screen* is a page: `ui.push` opens it with its transition and `ui.back` closes it, as do Escape, a pad's B and the system's back unless its *Closes on Back* is off. Hero tags fly between pages, and *Modal* stops the pointer reaching the game underneath. A canvas without that mark is a layer, shown or hidden where it is, like the HUD. A menu is a real Flutter focus scope, so the arrow keys move through it, Enter presses, and what has the focus is ringed in the theme's `primary`. Set *First focus* so it has somewhere to start. A pad works it through the `ui` map's `navigate`, `submit` and `cancel` actions.

**In the game.** `lib/game/game_app.dart` installs the screens once everything is registered:

```dart
await JustGameUi.install(engine); // every screen in assets/ui/screens.json
```

Game code finds a screen by name through `JustGameUi.of(engine)?.screens`, with `push('Pause')`, `back()`, `isOpen('Pause')`, and `reset()` on a restart. It can also run the same action a button would: `lib/game/boot/game_session.dart` opens DeviceLost and Complete with `UiActions.of(engine.context).run`. `lib/game/flow/game_flow_plugin.dart` uses `isOpen` to keep the game paused while a menu shows, and resumes it once none does. `GameBoot.extensions` includes `JustGameUi.extension`, so a level can hold text and buttons too.

The game imports only `package:just_ui_editor/just_ui_editor.dart`. `tool/check_release_imports.dart` fails if `package:just_ui_editor/editor.dart`, the Interface editor, can be reached from `lib/main.dart`.

**Looks.** `assets/ui/default.uitheme.json` is one file for the whole interface: colour roles (`primary`, `surface`, `danger`…), text styles (`title`, `body`, `caption`, `button`) and the sounds a menu makes. Edit it in the Interface editor's **Theme** tab. Each edit shows on the canvas at once, and Save writes the file. A widget names a *role*, not a colour, so restyling a game is this one file. The editor also offers any font in `assets/fonts/` by name, loaded from disk, with no rebuild. The game has to load fonts itself with `UiFonts.of(engine.context).loadAll`. The template does not do this yet, and has no `assets/fonts/` folder.

World-space UI (text over a head, a damage number, a sign) is painted on the game canvas at an entity's transform. It uses the same `UiTextComponent` as a screen, with the same styles and tags, and a `UiButtonComponent` works there too. The Level Designer's **Text** prefab places a text.

## The Asset Store

The shop button under the editor's transform tools (top right of the viewport), or Ctrl+Shift+G, opens the Asset Store, which is part of the editor. From there you can install art, sound, tilesets, editor tools and genre kits into the project.

**Every item is a Dart package.** The store puts content (sprites, sounds, tilesets) in `packages/{category}/{name}/`, and plugins — editor tools and kits — in `plugins/{category}/{name}/`.

- **Content** (sprites, sounds, tilesets) loads as `packages/<name>/…`. That is the same path in the editor and in the shipped game. The Assets dock lists it under **packages**.
- **Editor tools and kits** register themselves through two generated files:
  - `lib/editor/store_modules.g.dart`, which `lib/main_editor.dart` spreads into its modules
  - `lib/game/store_extensions.g.dart`, which `GameBoot.extensions` spreads into the engine

  Installing code needs a hot restart (R) or a restart of the editor. A kit may also show a snippet of setup code to add by hand.
- **Before anything changes, the store shows a preview** of exactly what will happen. It edits only its own marked block in `pubspec.yaml` (and `pubspec_overrides.yaml`), and records each item in `just_store.lock.json`.
- **A failed install puts everything back.** That includes a failed `pub get`, or a crash part-way.

The same store runs from the terminal:

```
just store install <id>       # or: just add <id>
just store list
just store restore            # folders missing after a clone
```

In this repository, the template's own editor packages are **linked** store items: the checkouts in the workspace's `plugins/<name>/` (`JustGameEngine/just_game_engine_workspace`, wired in through `pubspec_overrides.yaml`), listed in `just_store.lock.json`. The store registers them and finds their assets, but never moves or updates them. `just store vendor` copies them into `plugins/{category}/{name}/` for a copy of the template you share.

## Making the designer yours

The platformer is an `EditorModule` in `just_platformer_kit` (the workspace's `plugins/just_platformer_kit`), built only on the public contract. Your own game's components, prefabs, tools and overlays plug in the same way. The kit's README walks through it.

## Layout

```
assets/scenes/           the levels (JSON) and scenes.json, the play order
assets/sprites/          sprite projects, their sheets and atlases, animator graphs
assets/tilesets/         tilesets (.tileset.json) and their images
assets/maps/             Level Maps kept in files of their own (.map.json)
assets/timelines/        timelines (.timeline.json)
assets/ui/               the screens (.ui.json), screens.json (the list) and the theme
assets/input/            the controls (game.input.json)
assets/materials/        2-D materials (.material2d.json)
assets/audio/            the sounds, made by tool/make_sounds.dart
assets/project/          the project's tags and physics layers
assets/prefabs/          prefabs (.prefab.json): coins, gems, slimes, bats, crates, lanterns
assets/animators/        animator graphs (.animator.json)
assets/skeletons/        2-D skeletons (.skeleton2d.json): the golem, and the cove's crab,
                         tentacle, kelp, jellyfish, crane, lantern, keeper and gull
tool/                    the tools that make the art, the sounds and the level
lib/
  main.dart              ships
  main_editor.dart       authoring only
  editor/
    editor_wiring.dart   what the editor needs from the game, again after each hot reload
    store_modules.g.dart the store items' editor modules (generated)
  game/
    game_app.dart        the shipped game: engine, level and the screens
    store_extensions.g.dart  the store items' engine extensions (generated)
    boot/                engine, codecs and systems, shared by both entries
    state/               signal-based game state, read by the screens
    input/               loads assets/input/game.input.json; action names
    flow/                pause and resume through the pause action; LevelFlow: the level
                         again, or the next one
    ui/                  what the screens may read, do and place
    audio/               the play's sounds (GameAudioSystem)
    fx/                  the hit flash, ambient particles, the level's bursts and lamps
    enemies/             the 2-D skeletal enemies: golems slam, skeletons' hitboxes hurt
packages/{category}/{name}/  content the Asset Store installs (art, sound)
plugins/{category}/{name}/   plugins the Asset Store installs
pubspec_overrides.yaml   every Just package and plugin, from the workspace's checkouts
                         (JustGameEngine/just_game_engine_workspace: packages/, plugins/)
just_store.lock.json     what the Asset Store installed, and from where
```

## The character controller

This is where a platformer's feel lives, and none of it comes from physics. A rigid body with gravity and an impulse gives you a character that's technically correct and unpleasant to control. `PlayerControlComponent` adds coyote time, jump buffering, variable jump height, asymmetric rise and fall gravity, separate air and ground acceleration, and a fall-speed cap. It's all scrubbable in the inspector while the game runs. On a slope it stands still, runs up at its usual speed and stays on the ground running down.

The kit also provides one-way, crumbling and bouncy platforms, moving platforms, hazards, collectibles, patrol enemies, checkpoints, goals, camera zones and rectangle parallax, all in the platformer palette. Each is an entity placed under the Level Map, and spikes, springs and crumbling ground also paint as tiles. `platformer_2d` uses every one of them.

## Known gaps

- **Sensors cannot be toggled at runtime on the native backend.** Box2D forbids converting a shape between sensor and solid because it breaks the sensor event contract. Create the body as a sensor and gate it with `isActive` or a collision filter. The Dart call logs a warning rather than silently doing nothing.
- **The pure-Dart (web) narrow phase ignores body rotation**, so on web a rotated body collides as its unrotated shape. Use `lockRotation: true` on the `RigidBody2DComponent` of characters — the template does.
- **One-way platforms can differ slightly between backends on sloped geometry.** The native pre-solve callback receives only a contact point and normal, with no separation, so the normal threshold is the only signal available.
- **Map layers do not take part in y-sorting.** On a y-sorted layer their tiles draw beneath the sorted entities.
- **A piece of tiles cannot move at runtime yet.** Tiles cut out into an entity draw and collide where they were, but moving that entity while the game runs (a moving platform made of tiles) is not supported.
- **Export for Tiled writes tiles only.** The entities placed on a map are not written as Tiled objects.
- **Tilesets are cut from one image.** Tiled's image-collection tilesets are skipped on import, with a warning.

## Platforms

Windows, Android and web are verified building; the Box2D native wrapper compiles for `arm64-v8a`, `armeabi-v7a` and `x86_64`. iOS, macOS and Linux are expected to work — the native build is a code-asset hook with no per-platform configuration — but have not been built here.

On web the physics falls back to the pure-Dart backend, which now runs the same fixed 1/60 s timestep as Box2D. Before that, jump height depended on refresh rate. `engine.physics.isNative` says which backend is live: true is Box2D, and false on desktop means the native library failed to load. For diagnostics, `engine.physics.stats['backend']` names it on native platforms: `box2d_v3`, or `dart_fallback`; the web's engine has no `backend` key.
