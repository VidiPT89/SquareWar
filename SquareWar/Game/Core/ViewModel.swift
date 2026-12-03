//
//  ViewModel.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// The weapon and hands in first person, animated by movement, firing, reloading and switching.
extension GameSession {
    func viewModelInstances() -> [CubeInstance] {
        let id = activeWeapon
        let spec = id.spec
        if zoomLevel > 0 && spec.category == .sniper { return [] }
        let silenced = slots[currentSlot]?.silenced ?? false
        var offset: Vec3
        switch spec.category {
        case .pistol: offset = Vec3(0.15, -0.165, -0.3)
        case .knife: offset = Vec3(0.17, -0.19, -0.3)
        case .grenade: offset = Vec3(0.16, -0.19, -0.3)
        default: offset = Vec3(0.15, -0.165, -0.33)
        }
        var rx: Float = 0, ry: Float = -0.04, rz: Float = 0
        if zoomLevel > 0 {
            offset = Vec3(0.0, -0.118, -0.26)
            ry = 0
        }
        // Walking bob, idle breathing, look sway and crouch.
        let speedFraction = min(1, body.horizontalSpeed / 6) * (body.onGround ? 1 : 0.2)
        offset.x += sin(bobPhase) * 0.011 * speedFraction
        offset.y += -abs(cos(bobPhase)) * 0.012 * speedFraction + sin(time * 1.6) * 0.0025
        offset.x += MathX.clamp(sway.x, -0.04, 0.04) * 0.6
        offset.y += MathX.clamp(sway.y, -0.04, 0.04) * 0.6
        ry += MathX.clamp(sway.x, -0.06, 0.06) * 1.5
        offset.y -= body.crouchBlend * 0.012
        offset.y += min(0, body.velocity.y) * -0.002
        // Recoil kick.
        offset.z += viewKick * (spec.category == .sniper ? 0.07 : 0.035)
        rx += viewKick * (spec.category == .pistol ? 0.22 : 0.09)
        // Drawing the weapon.
        if drawTimer > 0 && spec.drawTime > 0 {
            let p = min(1, drawTimer / spec.drawTime)
            let e = p * p
            offset.y -= e * 0.22
            rx -= e * 0.9
            rz += e * 0.3
        }
        // Reload: dip and tilt, the magazine drops out and comes back.
        var magazineOffset = Vec3.zero
        if reloadTimer > 0 {
            let r = 1 - reloadTimer / spec.reloadTime
            let dip = sin(r * .pi)
            offset.y -= dip * 0.06
            rz += dip * 0.55
            rx += dip * 0.18
            if r > 0.15 && r < 0.55 { magazineOffset = Vec3(0, -0.35 * min(1, (r - 0.15) * 8), 0.05) }
            else if r >= 0.55 && r < 0.7 { magazineOffset = Vec3(0, -0.2 * (1 - (r - 0.55) / 0.15), 0) }
        }
        // Inspection: turn the weapon to look at it.
        if inspectTimer > 0 {
            let p = 1 - inspectTimer / 2.4
            let e = sin(p * .pi)
            ry += e * 1.1
            rz += e * 0.4
            offset.x -= e * 0.07
            offset.y += e * 0.03
        }
        // Silencer screwing.
        if silencerTimer > 0 {
            let e = sin((1 - silencerTimer / 1.3) * .pi)
            rz += e * 0.5
            ry += e * 0.4
        }
        // Knife swings.
        if spec.category == .knife && knifeTimer > 0 {
            let duration: Float = knifeHeavy ? 0.5 : 0.35
            let p = 1 - knifeTimer / duration
            let e = sin(p * .pi)
            if knifeHeavy {
                offset.z -= e * 0.12
                rx -= e * 0.5
            } else {
                ry += (p - 0.5) * 2.2 * e
                rz -= e * 0.9
                offset.x -= e * 0.08
            }
        }
        // Grenade: hold up with the pin out, then throw forward.
        if spec.category == .grenade {
            if pinPulled {
                offset += Vec3(-0.02, 0.05, 0.08)
                rx += 0.4
            }
            if throwTimer > 0 {
                let p = 1 - throwTimer / 0.4
                offset.z -= sin(p * .pi) * 0.25
                offset.y += sin(p * .pi) * 0.05
                rx -= sin(p * .pi) * 1.2
                if p > 0.35 { return [] }
            }
        }
        let base = Mat4.translation(offset) * .rotationY(ry) * .rotationX(rx) * .rotationZ(rz)
        let light = max(0.4, world.brightness(at: body.eyePosition)) * (nightVisionOn ? 1.2 : 1)
        var out: [CubeInstance] = []
        var boxes = WeaponModel.boxes(for: id, silenced: silenced)
        if spec.model.dual {
            boxes += WeaponModel.boxes(for: id).map { var b = $0; b.center.x -= 0.3; return b }
        }
        let sleeve = Progression.shared.selectedStyle.colors(for: playerTeam).map { $0.uniform * 0.85 } ?? Vec3(0.36, 0.34, 0.26)
        let glove = Vec3(0.14, 0.13, 0.12)
        // The chosen finish paints the body of guns (not knives, grenades or the bomb).
        let skin: WeaponSkin = spec.category == .knife || spec.category == .grenade || spec.category == .objective ? .factory : Progression.shared.selectedSkin
        for (index, b) in boxes.enumerated() {
            var transform = b.transform
            if b.part == .magazine && magazineOffset != .zero { transform = .translation(magazineOffset) * transform }
            var color = b.color
            if spec.category == .knife { color = Progression.shared.selectedKnife.color(base: color, part: b.part, block: index) }
            else if b.part != .magazine { color = skin.color(base: color, block: index) }
            out.append(CubeInstance(model: base * transform, color: Vec4(ColorSpace.linear(color), 1), light: light, fog: false))
        }
        for b in WeaponModel.arms(for: id, sleeve: sleeve, glove: glove) {
            out.append(CubeInstance(model: base * b.transform, color: Vec4(ColorSpace.linear(b.color), 1), light: light, fog: false))
        }
        // Muzzle flash: two crossed glowing boxes and a soft halo.
        if muzzleFlash > 0.05 && spec.category != .knife && spec.category != .grenade {
            let muzzle = WeaponModel.muzzle(for: id, silenced: silenced)
            let s = muzzleFlash
            let spin = Float(Int(time * 64) % 7) * 0.9
            let m = base * .translation(muzzle + Vec3(0, 0, -0.04)) * .rotationZ(spin)
            out.append(CubeInstance(model: m * .scale(Vec3(0.13 * s, 0.03 * s, 0.1 * s)), color: Vec4(1, 0.85, 0.45, 0.95), emissive: true, fog: false))
            out.append(CubeInstance(model: m * .scale(Vec3(0.03 * s, 0.13 * s, 0.1 * s)), color: Vec4(1, 0.85, 0.45, 0.95), emissive: true, fog: false))
            out.append(CubeInstance(model: m * .scale(Vec3(repeating: 0.09 * s)), color: Vec4(1, 0.6, 0.2, 0.5), emissive: true, fog: false))
        }
        return out
    }
}
