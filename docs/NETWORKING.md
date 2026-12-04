# Networking

Square War plays on the local network only: Wi-Fi or peer-to-peer between devices nearby, through MultipeerConnectivity. There is no server, no account and no online matchmaking.

## Model

- **Host-authoritative.** The host runs the whole match, bots included. Each remote player drives one soldier on the host.
- **Clients send controls** about 30 times a second (`NetInput`): movement, view angles, held and pressed actions. They move their own soldier at once (prediction) and are pulled back gently when the host disagrees.
- **The host sends snapshots** about 20 times a second (`NetSnapshot`): every soldier, the round, the scores, the bomb, smoke, fire, grenades in flight, hostages, and the state of the hill, the flags or the survival wave. Other soldiers are drawn smoothly between snapshots.
- **Events** that happen once (kills, chat, sounds, explosions, hits, the end of the match) are sent reliably.
- Buying and radio are requests the host checks before acting on them.

## Lobby

The host picks a mode, a map and the team size; guests join a team (or the squad, in survival) and empty places are filled with bots. Up to 10 players.

## Limits

- Local network only; play over the internet would need a server, which the game does not have.
- The host's device does all the simulation, so it should be the fastest one.

## Movement and purchases

The host sends movement sounds with the originating soldier ID and team. Clients skip their own predicted jump, landing and step echoes, apply the hearing range, and show nearby enemy movement when visual sound cues are enabled. All devices should run the same game build.

Purchase requests validate the soldier's life state, buy phase, spawn zone, funds, faction, escort restrictions and grenade capacity before charging. Equipment cannot be bought again when already complete. Night vision ownership is included in the receiving player's snapshot.
