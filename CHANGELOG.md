# Changelog

All notable changes to Square War are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- The app icon inside the game: it drops in on the splash screen and appears next to the logo in the main menu, on the About screen, in the pause menu and on the loading screen.
- Multi-kill call-outs over the crosshair (double, triple, quad, unstoppable, and ace when the player alone takes down the whole enemy team in a round), with a short fanfare and a little extra experience. Can be turned off in Settings › HUD.
- Low health warning: under 25 health the screen edges pulse red and a heartbeat plays, faster as health drops; steady red edges when flashes are reduced. Can be turned off.
- Main menu: a "Play again" button for the last quick match (mode, map, team, bots, difficulty and length), and a player card in the corner with avatar, name, level and experience bar that opens the profile.
- A kill marker on the crosshair: a larger red X that grows as it fades, apart from the hit marker.
- The pause menu shows your kills, deaths and assists so far, and the score in team modes.
- Multi-kill call-outs also show for players who joined a network match.
- A privacy manifest (PrivacyInfo.xcprivacy): no tracking, no data collected, and the reasons for the UserDefaults and system boot time APIs.
- ⌘R plays the last quick match again from the main menu.
- Match results: the numbers count up, and a level bar fills to where the match left it; the panel scrolls on short screens.
- Graphics: soft sky light that tints faces turned up with the sky's colour and faces turned down with a warm bounce, fog that glows towards the sun, a gentle highlight roll-off instead of hard clipping, a touch more colour, and a light vignette in matches.
- More detailed weapons: sights, a hammer, slide serrations, ejection ports, charging handles, triggers and handguard vents.

### Fixed

- Firing on iPhone and iPad no longer stutters: each shot used to create a new haptic generator, which woke the Taptic Engine cold, and stopped audio players on the main thread, which waits for the audio thread (nine times per shotgun blast). Haptic generators are now kept ready, player nodes are driven from their own queue, and the same sound is not started twice within 20 ms.
- A touch button whose press iOS cancels (a second finger, a system gesture) no longer stays held: the fire button could keep shooting after the finger was gone.
- Daily and weekly challenges are refreshed only when one advances, not on every shot.
- The app icon is now the Square War artwork (the two soldiers and the title), as shown on the App Store page; it was still the old voxel cube.
- Network matches: the host no longer gives each guest a second, frozen soldier; a guest who leaves hands their soldier to a bot instead of it repeating their last controls; the host no longer spends guests' money at the start of a round; the remote knife follows free for all and friendly fire; round-end banners of the newer modes reach the guests; pausing no longer freezes the match for everyone; a guest who closed the lobby panel still joins when the host starts.
- The training lessons "First shots", "Headshots" and "Wallbang" can be finished: taking down dummies now counts for them (and only for them, not for challenges or achievements).
- Restart no longer carries the previous match's experience, planted bomb, clutch or streak into the new one.
- The bomb no longer counts as a team kill for the planter's own side.
- Changing team is no longer offered in survival; the escorted soldier no longer picks up rifles; a teammate's grenade without friendly fire no longer strips armour; attackers in wingman wait before pushing, as in the other modes.
- Sound comes back after a call, Siri, new headphones or another output device; before, the game stayed silent until relaunched.
- iPhone and iPad: the stick and look area reset when a touch is cancelled or the controls close (the player no longer walks on alone after pausing); buttons stay clear of the Dynamic Island; edge swipes need a second swipe during a match; gyro aiming turns at the same speed at any frame rate and in both landscape orientations; going to the background pauses even with the buy menu open and saves stats and the edited map; time in the background no longer counts as time played.
- Erasing progress and statistics also clears them on the player's other devices, instead of them coming back through iCloud.
- The Game Center button gets its room in the menu when the sign-in finishes late; the app opens a single window on iPad.
- The local network permission prompt and the default player name are in Portuguese for Portuguese players; "Reduce flashes" starts from the system's Dim Flashing Lights setting.
- Performance: cube instances go into reused GPU buffers instead of a new buffer each frame; iPhones with ProMotion can run at 120 Hz; lighter 3D audio on iOS; hints, mission text and the buy menu's checks are worked out ten times a second instead of every frame; the compass redraws alone while turning, not the whole top bar.
- Mode names, mode descriptions, settings tabs, graphics presets, crosshair colours, loading tips and radio menu titles showed their raw keys (for example "mode.bombDefusal"): their keys were built by string interpolation, which looks up a different key.
- The splash screen no longer runs off the bottom on short screens such as an iPhone in landscape.

- Clearer movement audio: footsteps are louder, bots and network players emit positional jump and landing sounds, and nearby enemy movement also reaches visual sound cues on clients.
- Allies stay on the radar rim when far away, use outlined circles distinct from enemy squares, and show floor arrows and a bomb carrier label.
- Quick armour and defuse-kit purchase buttons, scrollable categories and explicit reasons for unavailable items.

- Visual sound cues (Settings › Game › Accessibility): enemy footsteps, shots and explosions appear around the crosshair, pointing where they came from.
- Music for matches (tense and quiet, so footsteps stay clear) and a march for the campaign, with a setting to turn match music off.
- Maps built in the editor sync through iCloud, deletions included.
- A button to step back through the editor's blocks on touch screens, and the use button in the editor for box corners.
- VoiceOver says which mode, map, chapter, settings tab or item is chosen, which are locked and how many stars a chapter has.
- App Store texts in English and Portuguese and the privacy policy updated for editor maps (docs/APP_STORE.md, PRIVACY.md).
- Wingman: two against two on a single bomb site, with 90-second rounds and a 12-round match (16 in a long match).
- King of the hill: a team scores a point for every second it holds the hill alone; the hill moves every minute. First to 150 points or the most points after 8 minutes.
- Free for all: no teams, first to 25 kills or the most kills after 8 minutes, with its own scoreboard and top bar.
- Beginner bot difficulty: slow reactions, loose aim and no grenades.
- Change team from the pause menu in offline team matches, keeping the teams even.
- A confirmation before leaving a match.
- Statistics: best kill streak, total time played, favourite map and favourite mode.
- Settings:
  - separate volumes for weapons, footsteps, ambience and the interface;
  - HUD size and opacity, and crosshair opacity;
  - a left-handed touch layout;
  - a battery saver (30 FPS, lower resolution on iPhone and iPad, shorter view distance, no shadows, fewer particles);
  - Delete local data.
- Versioned saves with a backup of the previous save; a damaged file is set aside and the backup is loaded.
- Wingman, King of the hill and free for all in local network matches; the host sends the hill and its points to every player.
- The hill on the radar, coloured by who holds it, with a marker on the rim when it is out of range.
- Capture the flag: bring the enemy flag home while yours is there; first to 3 captures. Flags on the map, on the carrier's back and on the radar; bots attack, defend, chase carriers and return dropped flags.
- Survival: 10 waves of enemies with better guns, armour and skill each wave, buying between waves, the fallen back for the break; alone, with bot teammates or with friends on the local network. Best wave in the statistics.
- Incendiary grenade: burning ground for 7 seconds that hurts anyone standing in it; smoke puts it out, and bots step out of it.
- Decoy grenade: fires short bursts that sound like the thrower's gun, draws enemy bots and shows on the enemy radar.
- At most four grenades per soldier.
- Campaign, Operation Broken Blocks: ten chapters (First Contact, Desert Strike, Frozen Echo, Silent Office, Harbor Lockdown, Underground Signal, Lost Territory, Black Reactor, Above the City, Final Square) across every map and mode, with briefings, radio lines, three bot levels, shorter matches and three stars each; progress is saved and synced with the rest.
- Map editor: build 64 × 64 maps in the first person (fly, remove and place 28 kinds of block, mark spawns and two bomb sites, pick the sky), saved on the device, then play them with bots in seven modes. Fill or clear whole boxes, undo up to 100 steps, and share maps as files or import maps others made.
- Spectator mode: a device on the same network can join a match that is already running and watch every soldier.
- Four new maps: Metro Line, Millbrook Village, Reactor Plant and Skyline Rooftops.
- Knife finishes, avatars and player cards; a few are earned with campaign stars.
- Aim assist for controllers and touch (never with a mouse or against other players), a high contrast HUD, and backup export and import of progress and statistics.
- Graphics presets (Low, Medium, High, Ultra), a 90 FPS limit, and controller settings for the right stick speed and the stick dead zone.
- Map ambiences synthesised in the game, more reverb indoors with the outside quieter, and optional falling snow and drifting dust.
- Escort: the attackers walk one of their own, armed only with a pistol (the main weapon is refunded), to either site and hold it for 4 seconds; the defenders win by taking that soldier down or by holding until time runs out. Bots escort, defend and play it over the local network.
- Overtime: a draw after regulation goes to halves of three rounds with $10000 for each side, until one squad leads.
- Settings: optional friendly fire (half strength, with a warning when you hit a teammate), a hit indicator switch, a compass under the scores naming the sites, the hill and the flags, and a crosshair that darkens over bright ground.
- A clear message with a way back to the menu when the graphics cannot be set up, instead of a black screen.
- iCloud sync of progress and statistics through iCloud key-value storage, with a setting to turn it off; a device adopts the iCloud copy only when it went further, and deleting local data deletes the iCloud copy too.
- Documentation: architecture, game design, controls, maps, networking, build, testing, performance, third-party notices and roadmap in `docs/`.
- `PRIVACY.md` and this changelog.

### Fixed

- Buying equipment no longer traps number-key navigation; 0 returns to categories.
- The host validates buy zones, round phase, grenade limits and already-owned equipment before charging remote players. Night vision purchases now reach the client.
- Remote players take fall damage; movement audio follows the spectator camera and ignores the owning client's predicted sound echo.
- Touch auto-fire cannot fire while a menu is open.
- Shots land where the crosshair says: the dynamic crosshair opens to the real spread of the shot (worked out from the field of view and the screen size), the camera shows the whole recoil kick and bullets leave from where it points, and the crosshair sits at the true centre of the screen on iPhones with a home indicator.
- Each weapon keeps its own feel: first-shot accuracy and the penalty for moving differ by weapon (pinpoint rifles and the heavy pistol standing still, steadier SMGs on the move, a loose machine gun), shotgun pellets no longer tighten when standing still, and the heavier sniper rifle is wilder without its scope.
- The kill-cam panel (who took you down, their weapon, the health they kept and the distance) now shows; it was worked out but never drawn.

### Removed

- Removed unused `MathX.smoothstep` and `MoveEvents.climbing`, plus the write-only `RadarBlip.enemy` field.
- Unused code: an old key help table, helpers and properties nothing called, an unused colour and 16 strings no screen showed.
- The duplicate privacy policy in docs; PRIVACY.md at the root is the one.
- Unused code: the never-sent `reached` and `targetHit` events, the `throughSmoke` flag (and the smoke check behind it on every kill), the `escorting` bot state, `winnerSquad`, `exitDistance`, the hostage's spawn point, `InputFrame.released`, and the "coming soon" branch of the mode cards with its string.

### Changed

- The icon inside the game now looks exactly like the app icon: the same rounded square as on the Home Screen, without the pixel corners and amber border.
- Skyline Rooftops has solid parapets with windows instead of glass railings, so the bots reach the sites instead of trading shots across the roofs.
- The bomb tactics test runs on all eight bomb maps with a fixed seed.
- New slogan on the splash screen and the main menu: "Small Blocks. Big Battles." / "Pequenos Blocos. Grandes Batalhas.".
- Test runs no longer write to the player's saves.
- 100 experience levels instead of 50.
- Every weapon has an original name, such as AK-Square, M4 Sentinel, Titan Eagle and Longshot 01; the grenades are the Frag, Flash, Smoke, Fire and Decoy Grenade.
- In a fight, bots near the enemy flag or carrying it keep running for it while shooting.
- The end-of-match score sent to network players follows the mode (team kills, hill points or own kills against the best).
- The network lobby picks mode and map from menus, shows each mode's rules and lists free-for-all players together.

## [1.0.0] - not yet released

The first version of the game:

- Bomb defusal, hostage rescue, team deathmatch, arms race, a ten-lesson training, free training and aim training.
- Six maps: Sandstone Citadel, Frostbyte Station, Harbor 17, Blocktown Office, Jungle Ruins and Pixel Arena.
- Bots in four skill levels that buy, throw grenades, answer radio commands and open sites together.
- Classic economy, 50 levels with weapon finishes, uniforms, crosshair colours and sprays, 16 achievements and Game Center leaderboards.
- Local network play for up to 10 players with ping in the scoreboard.
- Kill-cam, Arsenal with a 3D weapon view and recoil patterns, and one-time tips for the first matches.
- A Metal voxel engine written from scratch, synthesised spatial audio, Portuguese (Portugal) and English, and System, Light and Dark themes.
- Keyboard and mouse on Mac, touch controls on iPhone and iPad, and game controllers everywhere.
