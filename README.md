# 🟧 Square War

<p align="center">
  <img src="docs/SquareWar_logo.jpeg" alt="Square War" width="720">
</p>

> A voxel tactical shooter for iPhone, iPad and Mac: classic recoil and movement, destructible glass and a world made entirely of blocks, rendered by a Metal engine written from scratch.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red?style=for-the-badge)](https://github.com/VidiPT89/SquareWar/issues)
[![Request Feature](https://img.shields.io/badge/Request-Feature-blue?style=for-the-badge)](https://github.com/VidiPT89/SquareWar/issues)

---

## ✨ Features

- ✅ **Custom Metal voxel engine**: 16³ chunks meshed in parallel, hidden-face culling, per-vertex ambient occlusion, sky and lamp light propagation, MSAA 4x
- ✅ **Procedural pixel art**: every block texture is generated at 16×16 at launch, with mipmaps and a blocky sky with clouds and a square sun
- ✅ **Animated splash screen**: voxel blocks fall and bounce into the logo, with debris and synthesised impact sounds
- ✅ **Living main menu**: a camera orbits the Sandstone Citadel map behind the menus, with staggered animations and menu music
- ✅ **Classic movement**: acceleration, friction, air strafing, crouch-jump, step-up on slabs and fall damage at a fixed 64 Hz tick
- ✅ **24 weapons** with learnable spray patterns, wallbangs through wood, crates and glass, a silencer, scopes and a full buy menu
- ✅ **Grenades**: HE with blast damage and block destruction, flashbangs that depend on where you look, smoke that fills corridors, with a path preview in training
- ✅ **Free training**: unlimited money and dummies that stand, strafe and crouch, with hit zones (head ×4, stomach ×1.25, legs ×0.75) and armour
- ✅ **Aim training**: 60 seconds of shrinking, moving targets, scored by speed and precision, with a saved best result
- ✅ **Tactical HUD**: rotating radar, zone names, kill feed, damage numbers, dynamic crosshair, animated ammo and health
- ✅ **Spatial audio**: HRTF and reverb with AVAudioEngine; every sound is synthesised in code, no audio files
- ✅ **Every platform**: keyboard and mouse with pointer lock on Mac, game controllers, and touch controls with a floating joystick on iPhone and iPad
- ✅ **Bilingual**: Portuguese (Portugal) and English, switchable live
- ✅ **Themes**: System, Light and Dark
- ✅ **Statistics**: kills, headshots, accuracy, wallbangs, favourite weapon and aim training records

## 🛠️ Tech Stack

| Technology | Usage |
|------------|-------|
| **Swift 6** | Language, strict concurrency |
| **SwiftUI** | Menus, HUD and overlays |
| **Metal / MetalKit** | Voxel renderer and shaders |
| **AVAudioEngine** | Spatial audio and synthesised sound |
| **GameController** | Keyboard and gamepad input |
| **Swift Testing** | Unit tests |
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

| Action | Mac | Touch |
|--------|-----|-------|
| Move | W A S D | Left joystick |
| Look | Mouse | Drag on the right |
| Fire | Left click | Fire button |
| Aim / zoom / silencer | Right click | Scope button |
| Jump / crouch | Space / Ctrl or C | Buttons |
| Walk quietly | Shift | |
| Reload / inspect | R / F | Reload button |
| Weapons | 1 to 4, wheel, Q | Swap button |
| Drop / use | G / E | |
| Night vision | N | |
| Buy menu | B | Cart button |
| Pause | Esc | Pause button |

## 🧪 Testing

```bash
xcodebuild test -project SquareWar.xcodeproj -scheme SquareWar -destination 'platform=macOS'
```

Covers voxel raycasting, chunk meshing, hit zones and armour, recoil and weapon data, and that every string exists in both languages.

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
