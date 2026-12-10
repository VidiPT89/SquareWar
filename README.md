# 🟧 Square War

<p align="center">
  <img src="docs/SquareWar_logo.jpeg" alt="Square War" width="720">
</p>

> **Small Blocks. Big Battles.** A voxel tactical shooter for iPhone, iPad and Mac: classic recoil and movement, destructible glass and a world made entirely of blocks, rendered by a Metal engine written from scratch.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red?style=for-the-badge)](https://github.com/VidiPT89/SquareWar/issues)
[![Request Feature](https://img.shields.io/badge/Request-Feature-blue?style=for-the-badge)](https://github.com/VidiPT89/SquareWar/issues)

🇬🇧 [English](#-features) · 🇵🇹 [Português](#-português)

---

## 📸 Screenshots

| | |
|---|---|
| ![Sandstone Citadel](docs/screenshots/sandstoneCitadel.jpg) | ![Frostbyte Station](docs/screenshots/frostbyteStation.jpg) |
| **Sandstone Citadel** · bomb defusal | **Frostbyte Station** · bomb defusal |
| ![Harbor 17](docs/screenshots/harbor17.jpg) | ![Blocktown Office](docs/screenshots/blocktownOffice.jpg) |
| **Harbor 17** · bomb defusal | **Blocktown Office** · hostage rescue |
| ![Jungle Ruins](docs/screenshots/jungleRuins.jpg) | ![Pixel Arena](docs/screenshots/pixelArena.jpg) |
| **Jungle Ruins** · bomb defusal | **Pixel Arena** · team deathmatch and arms race |

## ✨ Features

### Game modes

- ✅ **Bomb defusal**: attackers plant at A or B, defenders stop them or defuse; rounds, buy time, half-time side switch, overtime after a draw, MVP and short (16 rounds) or long (30 rounds) matches
- ✅ **Hostage rescue**: defenders lead the hostages to the rescue zone through a two-floor office
- ✅ **Escort**: the attackers walk one of their own, armed only with a pistol, to a site and hold it for 4 seconds; the defenders win by taking that soldier down
- ✅ **Wingman**: two against two on a single bomb site, 90-second rounds and a 12-round match
- ✅ **Team deathmatch**: instant respawn with spawn protection, first team to the kill limit wins
- ✅ **King of the hill**: a team scores while it holds the hill alone; the hill moves every minute and shows on the radar
- ✅ **Capture the flag**: bring the enemy flag home while yours is there; first to 3 captures, with both flags on the radar
- ✅ **Free for all**: no teams, everyone against everyone, first to 25 kills
- ✅ **Arms race**: every kill swaps your weapon, through 16 weapons, ending with the knife
- ✅ **Survival**: alone or with a squad (bots or friends on the local network), hold out against 10 waves of stronger enemies, buying between waves
- ✅ **Campaign, Operation Broken Blocks**: ten chapters of the Sentinel Force against the Shadow Unit across every map and mode, each with a briefing, radio lines from command, a choice of bot level and three stars (win, then two chapter goals); a chapter opens once the one before has a star
- ✅ **Training**: ten guided lessons, from walking to winning a round, each scored with up to three stars
- ✅ **Free training and aim training**: unlimited money, moving dummies, a grenade path preview and a 60-second target course with saved records
- ✅ **Local network play**: host or join on the same Wi-Fi with MultipeerConnectivity, up to 10 players, empty places filled with bots, in every match mode; up to 4 more devices can join a running match to watch
- ✅ **Map editor**: build your own 64 × 64 maps in the first person, mark spawns and bomb sites, fill boxes, undo, choose the sky, share them as files and play them with bots

### Ten maps

Sandstone Citadel, Frostbyte Station, Harbor 17, Blocktown Office, Jungle Ruins, Pixel Arena, Metro Line (an underground station), Millbrook Village, Reactor Plant and Skyline Rooftops (walled roofs high above the street), each with its own sky, its own synthesised ambience (wind, cold wind, waves and gulls, insects and birds, office hum), optional falling snow or drifting dust, ladders, breakable glass and wood, named zones on the radar and spots the bots know for holding and throwing grenades. Broken blocks are restored every round.

### Bots that play as a team

- ✅ Five skill levels, from Beginner (slow, no grenades) to Expert, with different reaction times, aim and spray control
- ✅ They see only what is in front of them and not behind smoke, hear footsteps and shots, and are blinded by flashbangs
- ✅ They follow a plan each round: rush, split or hold a site, plant and defuse, guard or rescue hostages, rotate when the bomb is heard
- ✅ They buy according to the team's money (eco, force buy, full buy), throw smoke and flashbangs on their route, answer radio commands (follow me, hold, regroup, go A or B) and fall back to save their weapons when a round is lost
- ✅ They open a site together: one bot throws a flashbang or an HE in just before the team goes in, both to plant and to retake a planted bomb

### Economy and progression

- ✅ Classic economy: kill rewards per weapon class, round win rewards, a growing loss bonus and objective bonuses
- ✅ 100 levels of experience with unlocks: 8 generated weapon finishes (desert and forest camo, ice, lava, cobalt, neon, gold), 8 knife finishes, 10 pixel avatars, 9 player cards, 6 team uniforms, crosshair colours and 8 sprays; a few rare items are earned with campaign stars
- ✅ 16 achievements and 3 leaderboards in **Game Center** (see [docs/GameCenter.md](docs/GameCenter.md)), daily and weekly challenges, stars per map, and statistics by mode and map (K/D, accuracy, headshots, best kill streak, time played, favourite weapon, map and mode, win rate)
- ✅ **Safe saves**: progress and statistics are versioned, keep a backup of the previous save and recover from a damaged file
- ✅ **Backups**: export progress and statistics to a file and restore them on any device
- ✅ **iCloud sync**: progress, statistics and the maps you build follow you to your other iPhone, iPad or Mac signed in to the same iCloud (can be turned off)
- ✅ **Five grenades**: HE, flashbang, smoke, incendiary (burning ground that smoke puts out) and decoy (fake shots that draw enemies and show on their radar)

### Engine and presentation

- ✅ **Custom Metal voxel engine**: 16³ chunks meshed in parallel, hidden-face culling, per-vertex ambient occlusion, sky and lamp light, tinted sky light, sun-lit fog, highlight roll-off, MSAA 4x
- ✅ **Procedural pixel art**: every texture is generated at launch, with a blocky sky, clouds and a square sun
- ✅ **Animated splash screen and living menu**: falling blocks build the logo; a camera orbits a map behind the menus
- ✅ **Classic movement**: acceleration, friction, air strafing, crouch-jump, ladders and fall damage at a fixed 64 Hz tick
- ✅ **24 original weapons** (AK-Square, M4 Sentinel, Titan Eagle, Longshot 01 and more) with learnable spray patterns, wallbangs, a silencer, scopes and a full buy menu
- ✅ **Tactical HUD**: rotating radar with spotted enemies and the bomb, allies on the rim when far away and arrows for other floors, kill feed, scoreboard with ping in network matches, round banners, radio menu, money popups
- ✅ **Kill-cam**: after a death the camera turns to the killer and shows their weapon, the health they kept and the distance
- ✅ **Match feedback**: multi-kill call-outs (double, triple, quad, ace), red pulsing edges and a heartbeat at low health, a light vignette, and results that count up with a filling level bar
- ✅ **The app icon in the game**: on the splash screen, next to the menu logo, on the About screen, in the pause menu and while a map loads; the main menu also has a player card and a one-click "Play again"
- ✅ **Arsenal**: every weapon in a turning 3D view with your finish, its numbers and its recoil pattern
- ✅ **First-match tips** that show once each, when they become useful (buying, the bomb, grenades, the scoreboard, the radio)
- ✅ **Spatial audio**: clearer footsteps and positional jumps and landings for bots and network players, HRTF and reverb with AVAudioEngine; every sound is synthesised in code, including the music: a loop for the menus, a tense one for matches and a march for the campaign

### Every platform

- ✅ **Mac**: keyboard and mouse with pointer lock, every key can be remapped
- ✅ **iPhone and iPad**: floating joystick, buttons you can move, optional gyroscope aiming and fire-on-target; pointer lock with a keyboard and mouse on iPad
- ✅ **Game controllers** on every device
- ✅ **Bilingual**: Portuguese (Portugal) and English, switchable live; **themes**: System, Light and Dark
- ✅ **Settings for everyone**: separate volumes for weapons, footsteps, ambience and the interface, HUD size and opacity, crosshair opacity, a left-handed touch layout, graphics presets, controller stick speed and dead zone, a battery saver, optional friendly fire, a hit indicator, a compass with the sites, a crosshair that darkens over bright ground and a button that deletes every local save
- ✅ **Accessibility**: colour-blind team colours and symbols, reduced flashes, a high-contrast HUD, visual sound cues (enemy steps, shots and explosions shown around the crosshair) and VoiceOver in the menus
- ✅ **Change team** from the pause menu in offline team matches

## 🛠️ Tech Stack

| Technology | Usage |
|------------|-------|
| **Swift 6** | Language, strict concurrency |
| **SwiftUI** | Menus, HUD and overlays |
| **Metal / MetalKit** | Voxel renderer and shaders |
| **AVAudioEngine** | Spatial audio and synthesised sound |
| **GameController / CoreMotion** | Keyboard, gamepad and gyroscope input |
| **MultipeerConnectivity** | Local network matches |
| **GameKit** | Game Center achievements and leaderboards |
| **Swift Testing** | Unit, simulation and render tests |
| **XcodeGen** | Project generation |

No external dependencies.

## 🚀 Quick Start

### Requirements

- macOS 14 or later, iOS / iPadOS 17 or later
- Xcode 16 or later with the Metal Toolchain
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Installation

```bash
git clone https://github.com/VidiPT89/SquareWar.git
cd SquareWar
xcodegen generate
open SquareWar.xcodeproj
```

Pick the **SquareWar** scheme, choose **My Mac** or an iPhone/iPad and press **⌘R**.

## 📖 Usage

| Action | Mac (default keys) | Touch |
|--------|-----|-------|
| Move | W A S D | Left joystick |
| Look | Mouse | Drag on the right, or tilt with the gyroscope |
| Fire | Left click | Fire button, or automatic when on target |
| Aim / zoom / silencer | Right click | Scope button |
| Jump / crouch | Space / Ctrl | Buttons |
| Walk quietly | Shift | |
| Reload / inspect | R / F | Reload button |
| Weapons | 1 to 5, wheel, Q | Swap and grenade buttons |
| Use, plant, defuse, lead hostage | E (hold) | Use button |
| Drop | G | |
| Radio | Z / X / C, then 1 to 5 | Radio button |
| Scoreboard | Tab | Scoreboard button |
| Spray | T | |
| Buy menu | B | Cart button |
| Pause | Esc | Pause button |

Keys and controller buttons can be changed in **Settings › Controls**, and touch buttons can be moved in **Settings › Touch**. The buy menu has direct armour and defuse-kit buttons, explains unavailable purchases and supports number-key selection (0 returns to categories).

## 🧪 Testing

```bash
xcodebuild test -project SquareWar.xcodeproj -scheme SquareWar -destination 'platform=macOS'
```

Covers save versioning and recovery, iCloud copies, overtime, friendly fire, the compass, escort, the Wingman, King of the hill, capture the flag, survival and free-for-all rules, fire and decoy grenades, changing team, voxel raycasting, chunk meshing, hit zones and armour, recoil and weapon data, the economy and round rules, bot navigation on every map, full 5 against 5 bot matches, progression, network sync between a host and a client, offscreen rendering of every map with frame timing, and that every string exists in both languages.

The screenshots above are rendered by these tests. On an Apple Silicon Mac a 1600×900 frame with 4× MSAA takes 0.3 to 3 ms on the GPU, and the simulation and scene of a 5 against 5 match take 1 to 4 ms on the CPU. Another test plays bot-only bomb rounds on four maps and checks that attackers plant the bomb in a fair share of them.

---

## 🇵🇹 Português

> **Pequenos Blocos. Grandes Batalhas.** Um jogo de tiros tático em voxels para iPhone, iPad e Mac: recuo e movimento clássicos, vidro destrutível e um mundo feito só de blocos, desenhado por um motor Metal escrito de raiz.

### ✨ Funcionalidades

- ✅ **Campanha, Operação Blocos Partidos**: dez capítulos da Força Sentinela contra a Unidade Sombra, com briefing, mensagens do comando, nível dos bots à escolha e três estrelas por capítulo
- ✅ **Sons e tempo**: ambiente sintetizado em cada mapa (vento, mar e gaivotas, selva, escritório), mais eco dentro de edifícios, neve e poeira opcionais
- ✅ **Modos**: desarmar a bomba, resgate de reféns, escolta (levar um dos teus, só com pistola, até um local), Wingman (2 contra 2 num só local), combate por equipas, rei da colina, capturar a bandeira, todos contra todos, corrida às armas, sobrevivência (10 ondas de inimigos, sozinho ou em esquadrão), treino com dez lições, treino livre e treino de pontaria
- ✅ **Dez mapas**: Sandstone Citadel, Frostbyte Station, Harbor 17, Blocktown Office, Jungle Ruins, Pixel Arena, Metro Line, Millbrook Village, Reactor Plant e Skyline Rooftops, com escadas, vidro e madeira que partem e zonas com nome no radar
- ✅ **Bots que jogam em equipa**: cinco níveis, de Iniciante a Especialista, veem e ouvem como um jogador, compram conforme o dinheiro da equipa, atiram granadas, respondem às ordens de rádio e recuam para salvar a arma quando a ronda está perdida; abrem os locais em conjunto com um flash ou uma HE, para armar e para retomar a bomba
- ✅ **Economia clássica**: recompensas por abate e por ronda, bónus de derrotas seguidas e bónus de objetivo
- ✅ **Progressão**: 100 níveis com acabamentos de armas gerados (camuflado, gelo, lava, ouro…), fardas de equipa, cores da mira e sprays para desbloquear, 16 conquistas e 3 tabelas de classificação no Game Center, desafios diários e semanais, estrelas por mapa e estatísticas por modo e por mapa, com melhor série de abates, tempo de jogo e mapa e modo favoritos
- ✅ **Gravação segura**: o progresso e as estatísticas têm versão, guardam uma cópia da gravação anterior e recuperam de um ficheiro estragado
- ✅ **Editor de mapas**: constrói os teus mapas na primeira pessoa, marca bases e locais de bomba e joga-os com bots
- ✅ **Modo espectador**: outro dispositivo na mesma rede pode entrar numa partida a decorrer para ver
- ✅ **Cosméticos**: acabamentos de armas e facas, avatares, cartões de jogador, uniformes e sprays, alguns ganhos com estrelas da campanha
- ✅ **Cópias de segurança**: exportar e importar o progresso e as estatísticas num ficheiro
- ✅ **Sincronização com a iCloud**: o progresso, as estatísticas e os mapas que constróis acompanham-te nos teus outros iPhone, iPad ou Mac com a mesma iCloud (pode ser desligada)
- ✅ **Cinco granadas**: HE, flash, fumo, incendiária (chão a arder que o fumo apaga) e de distração (tiros falsos que atraem os inimigos e aparecem no radar deles)
- ✅ **Reação na partida**: anúncios de mortes seguidas (dupla, tripla, quádrupla, ace), margens vermelhas e batimento cardíaco com pouca vida, vinheta suave e resultados que contam com barra de nível
- ✅ **O ícone dentro do jogo**: na apresentação, ao lado do logótipo do menu, no Acerca, na pausa e no carregamento; o menu principal tem ainda o cartão do jogador e um botão "Jogar outra vez"
- ✅ **Kill-cam, Arsenal e dicas**: depois de morrer, a câmara mostra quem te abateu; o Arsenal mostra cada arma em 3D com os valores e o padrão de recuo; dicas curtas aparecem uma vez nas primeiras partidas
- ✅ **Rede local**: cria ou entra numa partida na mesma rede Wi-Fi, até 10 jogadores, com bots nos lugares vazios, em todos os modos de partida
- ✅ **Motor Metal próprio**: chunks de 16³ gerados em paralelo, oclusão ambiente, luz do céu e de candeeiros, MSAA 4x
- ✅ **Som espacial** sintetizado em código, sem ficheiros de áudio, incluindo a música do menu, das partidas e da campanha
- ✅ **Todas as plataformas**: teclado e rato no Mac com teclas configuráveis, joystick, botões móveis e giroscópio no iPhone e iPad, comandos de jogo
- ✅ **Bilingue** (Português de Portugal e Inglês) e **temas** Sistema, Claro e Escuro
- ✅ **Acessibilidade**: cores e símbolos de equipa para daltónicos, menos clarões, HUD de alto contraste, sons no ecrã (passos, tiros e explosões inimigas à volta da mira) e VoiceOver nos menus
- ✅ **Definições para todos**: volumes separados para armas, passos, ambiente e interface, tamanho e opacidade do HUD, opacidade da mira, disposição para canhotos, poupança de bateria, fogo amigo opcional, indicador de acerto, bússola com os locais, mira que escurece sobre fundo claro e um botão para apagar os dados locais; prolongamento depois de um empate; **mudar de equipa** no menu de pausa

### 🚀 Como começar

```bash
git clone https://github.com/VidiPT89/SquareWar.git
cd SquareWar
xcodegen generate
open SquareWar.xcodeproj
```

Escolhe o esquema **SquareWar**, seleciona **My Mac** ou um iPhone/iPad e carrega em **⌘R**. Requer macOS 14 ou iOS / iPadOS 17, Xcode 16 com a Metal Toolchain e o [XcodeGen](https://github.com/yonaskolb/XcodeGen).

### 📖 Controlos

As teclas, os botões do comando e a posição dos botões de toque mudam-se nas **Definições**. Por omissão: W A S D para mover, rato para olhar e disparar, Espaço para saltar, Ctrl para agachar, R para recarregar, E (manter) para usar, armar e desarmar, B para comprar, Z / X / C para o rádio, Tab para o marcador e Esc para pausa.

### 🧪 Testes

```bash
xcodebuild test -project SquareWar.xcodeproj -scheme SquareWar -destination 'platform=macOS'
```

Os testes cobrem o motor, as armas, a economia e as rondas, a navegação dos bots em todos os mapas, partidas completas de 5 contra 5, a sincronização em rede, o desenho de cada mapa fora do ecrã e as traduções.

---

## 📚 Documentation

[Architecture](docs/ARCHITECTURE.md) · [Game design](docs/GAME_DESIGN.md) · [Controls](docs/CONTROLS.md) · [Maps](docs/MAP_DESIGN.md) · [Networking](docs/NETWORKING.md) · [Build](docs/BUILD.md) · [Testing](docs/TESTING.md) · [Performance](docs/PERFORMANCE.md) · [Game Center](docs/GameCenter.md) · [Privacy](PRIVACY.md) · [Third-party notices](docs/THIRD_PARTY_NOTICES.md) · [Roadmap](docs/ROADMAP.md) · [Changelog](CHANGELOG.md)

---

## 📄 License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.

## 👨‍💻 Author

**David Arsénio Martins**

- 🌐 Website: [ividi.dev](https://ividi.dev)
- 🐙 GitHub: [@VidiPT89](https://github.com/VidiPT89)

## 🤝 Contributing

Contributions, issues and feature requests are welcome. Feel free to open an [issue](https://github.com/VidiPT89/SquareWar/issues).

---

<div align="center">

Developed by [David Arsénio Martins](https://ividi.dev)

⭐ If you like this project, give it a star!

</div>

---

Developed by David Arsénio Martins
https://ividi.dev/ · https://github.com/VidiPT89/
