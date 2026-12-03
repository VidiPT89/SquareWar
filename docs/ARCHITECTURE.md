# Architecture

Square War is one Swift 6 code base for iPhone, iPad and Mac. It has no third-party dependencies: SwiftUI draws the menus and the HUD, Metal draws the world, and AVAudioEngine plays sounds that are synthesised when the app starts.

## Layers

| Folder | What lives there |
|---|---|
| `App` | Entry point, router between splash, menus and match, `AppSettings` (every preference, saved in `UserDefaults`) |
| `Splash`, `Menus` | SwiftUI screens: main menu, play, network lobby, arsenal, progress, statistics, settings, about |
| `Game/Core` | `GameSession`, the match in progress: player, inventory, combat, grenades, fire and decoys, saved statistics |
| `Game/Match` | Rules of every mode (`MatchFlow`, `MoreModes`, `ObjectiveModes`), bots (`Bot`, `BotBrain`, `NavGrid`), progression, missions |
| `Game/World` | Voxel grid in 16³ chunks, blocks and textures, chunk meshing, the maps |
| `Game/Physics` | Player movement and collisions, voxel ray casting |
| `Game/Render` | Metal renderer, shaders, texture atlas, particles |
| `Game/HUD` | HUD, buy menu, scoreboard, radar, pause menu, first-match tips |
| `Game/Input` | Keyboard and mouse, game controllers, touch controls, gyroscope, key bindings |
| `Game/Audio` | Sound synthesis and the audio engine with separate mixes |
| `Game/Network` | Local network play over MultipeerConnectivity |
| `Shared` | Localisation, maths, saves (`SaveFile`), iCloud sync (`CloudSync`), Game Center, theme, voxel font and logo |

## The match loop

- `GameSession.tick` runs the simulation at a fixed 64 Hz: input, movement, weapons, grenades, bots, match rules. Every rule timer lives here, so a match behaves the same whatever the frame rate and even with no window (the tests run matches this way).
- `GameSession.frame` only draws: it turns the state into cube instances for the renderer and refreshes the HUD model.
- The HUD reads an `@Observable` `HUDModel` that the session updates only when a value changes, so SwiftUI redraws little.

## Modes

`GameMode` describes each mode with a few flags (`hasTeams`, `isRoundBased`, `hasBomb`, `respawnsInMatch`, `givesLoadout`, `usesEconomy`, `squadOnly`), and the shared flow branches on those flags rather than on mode names where it can. Who may hurt whom is decided by one function, `hostile(_:_:)`, which is what makes free for all possible without special cases in combat, grenades and bot perception.

## Bots

Each bot is a struct with a state (moving, holding, combat, following, planting, defusing...) and a personality (aggression, sniper preference). `BotBrain` decides every 0.15 s and steers every tick. Bots see only inside their field of view and not through smoke, hear footsteps, shots and decoys, and find paths with A* over the walkable cells of `NavGrid`.

## Saves

- Settings: `UserDefaults`.
- Progress and statistics: JSON in Application Support through `SaveFile`, with a format version, a backup of the previous save, and recovery from a damaged file.
- iCloud: `CloudSync` keeps a copy of both in iCloud key-value storage; a device adopts the copy only when it went further.
