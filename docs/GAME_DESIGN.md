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

## Grenades

Frag (HE), flash, smoke, fire (incendiary) (burning ground for 7 seconds that smoke puts out) and decoy (fake shots of the thrower's gun, heard by bots and shown on the enemy radar). At most four grenades, two flashbangs.

## Economy

Start money, kill rewards by weapon class, round win rewards, a growing loss bonus and objective bonuses, capped at 16 000. Survival pays a reward for every wave cleared.

## Progression

100 levels of experience. Levels unlock cosmetics only: weapon finishes, team uniforms, sprays and crosshair colours. No purchase gives an advantage, and there are no paid random boxes.

## Weapon names

Every weapon carries an original name: Raptor .45, Viper 18, Titan Eagle, SW-9 Twins and Phantom Compact (pistols); Thunder 12 and Hammer X (shotguns); Falcon SMG, Cobra 90, Wasp 9 and Vector X (submachine guns); Ranger 556, Bulldog AR, AK-Square, M4 Sentinel, Vortex 47 and Storm A3 (rifles); Longshot 01 and Titan Sniper (precision rifles); Atlas MG (machine gun); Combat Knife. Internal identifiers in the code are short tags and never shown.

## Friendly fire

Off by default. When on, bullets, fire and grenades hurt teammates at half strength, a warning shows when the player hits one, and a team kill costs money and a kill.
