# Testing

The tests use Swift Testing and run on the Mac:

```bash
xcodebuild -project SquareWar.xcodeproj -scheme SquareWar -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

A full run takes about six minutes, because several tests play whole matches between bots at the fixed tick rate, without a window.

## What is covered

- **Engine**: voxel grid and chunk meshing, ray casting, movement and collisions, ladders, breakable blocks.
- **Weapons**: damage by zone and armour, recoil, reloads, buying, dropping and picking up.
- **Saves**: versioned files, backups, recovery from a damaged save, legacy files; iCloud copies adopted only when they went further.
- **Match rules**: economy, rounds, the bomb, hostages, side switch, every respawn mode, wingman, king of the hill, free for all, capture the flag, survival waves.
- **Grenades**: smoke blocking sight, flashbangs, fire that hurts and that smoke puts out, decoys that bots hear.
- **Bots**: they plant, defuse, go for the hill, take flags, and play bomb rounds on every bomb map.
- **Local network**: a host and a client in one process through a loopback, in team deathmatch, king of the hill, free for all and wingman.
- **Localisation**: every key has English and Portuguese text.

Test runs never write to the player's saves or to iCloud.

## Not covered by automated tests

Touch controls, game controllers, Metal output and a real network match between two devices are checked by hand.
