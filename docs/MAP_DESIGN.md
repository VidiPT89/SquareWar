# Map design

Every map is original and written in code, block by block, in `Game/World/MapDefinitions.swift` and `MoreMaps.swift`.

| Map | Setting | Modes |
|---|---|---|
| Sandstone Citadel | Desert town: sandstone, courtyards, a long lane and tunnels | Bomb defusal, wingman, and every respawn mode |
| Frostbyte Station | Snowy industrial site: warehouses, containers, towers | Bomb defusal, wingman, and every respawn mode |
| Harbor 17 | Port: coloured containers, cranes, warehouses | Bomb defusal, wingman, and every respawn mode |
| Jungle Ruins | Ruins in the forest: bridges, caves, levels | Bomb defusal, wingman, and every respawn mode |
| Blocktown Office | Two-floor office with a garage and a rescue zone | Hostage rescue, team deathmatch, free for all, arms race, survival |
| Pixel Arena | Small symmetric arena with a central tower | Team deathmatch, king of the hill, capture the flag, free for all, arms race, survival |
| Aim Range | Target course | Aim training |

## What each map defines

- Spawn points for both teams (also used as flag bases in capture the flag).
- Bomb sites, hostage and rescue zones where the mode needs them, and hills for king of the hill.
- Named zones shown on the radar.
- Hold spots and grenade spots the bots know.
- Ladders, breakable glass and wood, restored every round.
- Sky, light level and footstep materials.

Bot navigation is built from the blocks when the map loads, so changing a map needs no extra data.

## Rules for new maps

- Two or three routes between spawns, with cover every few steps.
- Sites reachable from both spawns in similar time.
- No copies of layouts, textures or names from other games.
