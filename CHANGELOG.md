# Changelog

All notable changes to Square War are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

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
- `PRIVACY.md` and this changelog.

### Changed

- New slogan on the splash screen and the main menu: "Small Blocks. Big Battles." / "Pequenos Blocos. Grandes Batalhas.".
- Test runs no longer write to the player's saves.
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
