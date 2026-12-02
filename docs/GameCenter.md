# Game Center

Square War signs the player in to Game Center at launch, reports achievements and submits three leaderboard scores. Progress is always kept on the device as well, so everything works without a Game Center account; achievements earned before signing in are sent on the next sign-in.

The app record is **Square War** (`dev.ividi.squarewar`, SKU `squarewar-2026`, primary language Portuguese (Portugal)) in App Store Connect, with Game Center enabled and every leaderboard and achievement below already created, with both localisations and images.

The capability is in `Config/SquareWar-iOS.entitlements` and `Config/SquareWar-macOS.entitlements` (`com.apple.developer.game-center`). Achievements and leaderboards only appear once they exist in App Store Connect with the identifiers below (**App › Services › Game Center**). Each achievement needs a 1024×1024 image; they are in [`docs/gamecenter`](gamecenter) and are drawn by `GameCenterArtTests`:

```bash
TEST_RUNNER_SQWAR_GC_ART="$PWD/docs/gamecenter" xcodebuild test -project SquareWar.xcodeproj -scheme SquareWar \
  -destination 'platform=macOS' -only-testing:SquareWarTests/GameCenterArtTests
```

## Leaderboards

All are **Classic**, **Integer** format, **High to low**, with scores submitted as they change.

| Identifier | English | Português |
|---|---|---|
| `sw.experience` | Experience | Experiência |
| `sw.aimlab` | Aim Lab best score | Melhor pontuação na mira |
| `sw.kills` | Total kills | Total de abates |

## Achievements

All are visible (not hidden), achievable once, 985 points in total. Localisations: English (U.S.) and Portuguese (Portugal).

| Identifier | Points | Title (EN) | Before earning (EN) | After earning (EN) | Título (PT) | Antes (PT) | Depois (PT) | Image |
|---|---|---|---|---|---|---|---|---|
| `sw.firstBlood` | 10 | First blood | Take down your first enemy. | You took down your first enemy. | Primeiro sangue | Abate o teu primeiro inimigo. | Abateste o teu primeiro inimigo. | `gamecenter/sw.firstBlood.png` |
| `sw.sharpshooter` | 75 | Sharpshooter | Land 100 headshot kills. | You landed 100 headshot kills. | Atirador de elite | Faz 100 abates com tiro na cabeça. | Fizeste 100 abates com tiro na cabeça. | `gamecenter/sw.sharpshooter.png` |
| `sw.wallbanger` | 25 | Through and through | Take down an enemy through a wall. | You took down an enemy through a wall. | De lado a lado | Abate um inimigo através de uma parede. | Abateste um inimigo através de uma parede. | `gamecenter/sw.wallbanger.png` |
| `sw.demolition` | 50 | Demolition | Plant the bomb 10 times. | You planted the bomb 10 times. | Demolição | Arma a bomba 10 vezes. | Armaste a bomba 10 vezes. | `gamecenter/sw.demolition.png` |
| `sw.defuser` | 50 | Steady hands | Defuse the bomb 5 times. | You defused the bomb 5 times. | Mãos firmes | Desarma a bomba 5 vezes. | Desarmaste a bomba 5 vezes. | `gamecenter/sw.defuser.png` |
| `sw.rescuer` | 50 | Rescuer | Rescue 10 hostages. | You rescued 10 hostages. | Salvador | Resgata 10 reféns. | Resgataste 10 reféns. | `gamecenter/sw.rescuer.png` |
| `sw.clutch` | 75 | Clutch | Win a round alone against three or more. | You won a round alone against three or more. | Decisivo | Ganha uma ronda sozinho contra três ou mais. | Ganhaste uma ronda sozinho contra três ou mais. | `gamecenter/sw.clutch.png` |
| `sw.ecoWarrior` | 50 | Eco warrior | Win 5 rounds with only a pistol. | You won 5 rounds with only a pistol. | Guerreiro poupado | Ganha 5 rondas só com pistola. | Ganhaste 5 rondas só com pistola. | `gamecenter/sw.ecoWarrior.png` |
| `sw.flashMaster` | 50 | Lights out | Blind 25 enemies with flashbangs. | You blinded 25 enemies with flashbangs. | Apagar as luzes | Encandeia 25 inimigos com flashbangs. | Encandeaste 25 inimigos com flashbangs. | `gamecenter/sw.flashMaster.png` |
| `sw.marathon` | 100 | Marathon | Play 50 matches. | You played 50 matches. | Maratona | Joga 50 partidas. | Jogaste 50 partidas. | `gamecenter/sw.marathon.png` |
| `sw.champion` | 75 | Champion | Win 10 matches. | You won 10 matches. | Campeão | Ganha 10 partidas. | Ganhaste 10 partidas. | `gamecenter/sw.champion.png` |
| `sw.expertSlayer` | 100 | Expert slayer | Win a match against expert bots. | You won a match against expert bots. | Caçador de peritos | Ganha uma partida contra bots peritos. | Ganhaste uma partida contra bots peritos. | `gamecenter/sw.expertSlayer.png` |
| `sw.armsRaceWinner` | 50 | Full arsenal | Win an Arms Race. | You won an Arms Race. | Arsenal completo | Ganha uma Corrida às Armas. | Ganhaste uma Corrida às Armas. | `gamecenter/sw.armsRaceWinner.png` |
| `sw.aimAce` | 75 | Aim ace | Score 3000 points in the Aim Lab. | You scored 3000 points in the Aim Lab. | Ás da mira | Faz 3000 pontos no Laboratório de Mira. | Fizeste 3000 pontos no Laboratório de Mira. | `gamecenter/sw.aimAce.png` |
| `sw.graduate` | 50 | Graduate | Complete every training lesson. | You completed every training lesson. | Formado | Conclui todas as lições de treino. | Concluíste todas as lições de treino. | `gamecenter/sw.graduate.png` |
| `sw.collector` | 100 | Collector | Unlock every weapon finish. | You unlocked every weapon finish. | Colecionador | Desbloqueia todos os acabamentos de armas. | Desbloqueaste todos os acabamentos de armas. | `gamecenter/sw.collector.png` |
