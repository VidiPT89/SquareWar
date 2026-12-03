# Game design

## Pillars

1. **Skill first.** Recoil patterns, movement accuracy, economy and map knowledge decide fights.
2. **Readable blocks.** Every world, soldier and weapon is made of cubes, with clear team colours and symbols.
3. **Complete offline.** Every mode works with bots and no connection.

## Teams

Two original factions: the attackers (red and brown, flame symbol) and the defenders (blue and grey, shield symbol). Colour-blind colours and team symbols keep them apart for everyone.

## Modes

| Mode | Goal |
|---|---|
| Bomb defusal | Plant at A or B, or stop the plant and defuse. Economy, rounds, side switch at half time, overtime after a draw (halves of three rounds, $10000 each) |
| Hostage rescue | Lead hostages to the rescue zone, or stop it |
| Escort | One attacker, pistol only, must hold a site for 4 seconds; the defenders win by taking that soldier down or by running out the clock |
| Wingman | Two against two on one bomb site, short rounds |
| Team deathmatch | Respawns, first team to the kill limit |
| King of the hill | Hold the hill alone to score; it moves every minute |
| Capture the flag | Bring the enemy flag home while yours is there; 3 captures win |
| Free for all | Everyone against everyone, 25 kills |
| Arms race | Every kill swaps the weapon, the knife last |
| Survival | 10 waves of stronger enemies; buy between waves; the squad falls only when all are down at once |
| Training, free training, aim training | Lessons, a sandbox and a timed target course |

## Campaign

Operation Broken Blocks: ten chapters, always as the Sentinel Force. Each chapter fixes the map, mode, bots, length (6 or 8 rounds, 6 survival waves) and two goals; winning is the first star, each goal met in a win is another. The bots can be set one level easier or harder. A chapter opens when the one before has a star.

| # | Chapter | Map | Mode |
|---|---|---|---|
| 1 | First Contact | Pixel Arena | Team deathmatch |
| 2 | Desert Strike | Sandstone Citadel | Bomb defusal |
| 3 | Frozen Echo | Frostbyte Station | King of the hill |
| 4 | Silent Office | Blocktown Office | Hostage rescue |
| 5 | Harbor Lockdown | Harbor 17 | Bomb defusal |
| 6 | Underground Signal | Jungle Ruins | Escort |
| 7 | Lost Territory | Jungle Ruins | Capture the flag |
| 8 | Black Reactor | Frostbyte Station | Survival |
| 9 | Above the City | Sandstone Citadel | Wingman |
| 10 | Final Square | Harbor 17 | Bomb defusal |

## Grenades

Frag (HE), flash, smoke, fire (incendiary) (burning ground for 7 seconds that smoke puts out) and decoy (fake shots of the thrower's gun, heard by bots and shown on the enemy radar). At most four grenades, two flashbangs.

## Economy

Start money, kill rewards by weapon class, round win rewards, a growing loss bonus and objective bonuses, capped at 16 000. Survival pays a reward for every wave cleared.

## Progression

100 levels of experience. Levels unlock cosmetics only: weapon finishes, knife finishes, avatars, player cards, team uniforms, sprays and crosshair colours. Three rare items need campaign stars instead: the Broken Blocks card (10), the Sentinel avatar (15) and the Sentinel knife (all 30). No purchase gives an advantage, and there are no paid random boxes.

## Weapon names

Every weapon carries an original name: Raptor .45, Viper 18, Titan Eagle, SW-9 Twins and Phantom Compact (pistols); Thunder 12 and Hammer X (shotguns); Falcon SMG, Cobra 90, Wasp 9 and Vector X (submachine guns); Ranger 556, Bulldog AR, AK-Square, M4 Sentinel, Vortex 47 and Storm A3 (rifles); Longshot 01 and Titan Sniper (precision rifles); Atlas MG (machine gun); Combat Knife. Internal identifiers in the code are short tags and never shown.

## Friendly fire

Off by default. When on, bullets, fire and grenades hurt teammates at half strength, a warning shows when the player hits one, and a team kill costs money and a kill.

## Maps

| Map | Setting | Sites |
|---|---|---|
| Sandstone Citadel | Desert fortress | A, B |
| Frostbyte Station | Arctic research base | A, B |
| Harbor 17 | Container port | A, B |
| Blocktown Office | Office floor | Hostages |
| Jungle Ruins | Temple in the jungle | A, B |
| Pixel Arena | Symmetric arena | Hills |
| Metro Line | Underground station: depot at A, ticket hall at B | A, B |
| Millbrook Village | Farming village: barn at A, market square at B | A, B |
| Reactor Plant | Power plant: cooling tower at A, reactor hall at B | A, B |
| Skyline Rooftops | Walled rooftops (parapets with windows) and railed bridges: helipad at A, billboard roof at B | A, B |

## Aim assist

Only for controllers and touch, never with a mouse and never against other people on the network. Over a visible enemy close to the crosshair the aim slows to 60 %, and while the player is already turning or moving it follows that enemy a little. Scoped sniper rifles get none. It can be turned off.

## Map editor

Maps are 64 × 24 × 64 blocks, start as a field of grass and are saved as JSON (run-length encoded blocks) in Application Support. The editor runs inside the game: the player flies through blocks, fire removes the block in the crosshair, aim places the chosen block against it, and the weapon keys cycle through 28 blocks and four markers (attacker spawn, defender spawn, site A, site B). The use key marks a corner: the next place or remove fills or clears the whole box up to the block in the crosshair (up to 6000 blocks, never the bedrock). Reload undoes, up to 100 steps. Maps can be shared as a file and imported, always as a new map. Light is worked out again shortly after each change and the map saves itself every 20 seconds and on leaving. Without placed spawns each side gets five along its end of the map. Bomb defusal and wingman need both sites; team deathmatch, free for all, king of the hill, arms race and free training play on any map. Custom maps stay on the device and are not offered for network play.

## Spectators

While a network match runs, the host keeps advertising it as live. Up to four more devices can join to watch: they get the match setup and the shared snapshot without a soldier of their own, follow any living soldier from behind (fire for the next, aim for the previous) and see the final score as attackers against defenders.
