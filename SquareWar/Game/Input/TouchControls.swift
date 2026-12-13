//
//  TouchControls.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Every on-screen button, with its place on a landscape screen (fractions of width and height).
enum TouchControl: String, CaseIterable, Identifiable {
    case pause, buy, scoreboard, radio, weapon, grenade, reload, crouch, aim, jump, use, fire

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .pause: "pause.fill"
        case .buy: "cart.fill"
        case .scoreboard: "list.number"
        case .radio: "antenna.radiowaves.left.and.right"
        case .weapon: "arrow.triangle.2.circlepath"
        case .grenade: "circle.circle"
        case .reload: "arrow.clockwise"
        case .crouch: "chevron.down.2"
        case .aim: "scope"
        case .jump: "arrow.up"
        case .use: "hand.raised.fill"
        case .fire: "flame.fill"
        }
    }

    var titleKey: String { "touch.\(rawValue)" }

    var defaultPoint: CGPoint {
        switch self {
        case .pause: CGPoint(x: 0.08, y: 0.09)
        case .buy: CGPoint(x: 0.15, y: 0.09)
        case .scoreboard: CGPoint(x: 0.22, y: 0.09)
        case .radio: CGPoint(x: 0.29, y: 0.09)
        case .weapon: CGPoint(x: 0.67, y: 0.5)
        case .grenade: CGPoint(x: 0.77, y: 0.5)
        case .reload: CGPoint(x: 0.67, y: 0.68)
        case .crouch: CGPoint(x: 0.67, y: 0.86)
        case .aim: CGPoint(x: 0.77, y: 0.68)
        case .jump: CGPoint(x: 0.77, y: 0.86)
        case .use: CGPoint(x: 0.89, y: 0.47)
        case .fire: CGPoint(x: 0.89, y: 0.74)
        }
    }

    var baseSize: CGFloat {
        switch self {
        case .pause, .buy, .scoreboard, .radio: 40
        case .fire: 92
        case .jump: 58
        case .crouch, .aim: 52
        default: 46
        }
    }

    /// Held while touched (the rest are taps).
    var heldAction: GameAction? {
        switch self {
        case .crouch: .crouch
        case .aim: .aim
        case .jump: .jump
        case .use: .use
        case .scoreboard: .scoreboard
        default: nil
        }
    }

    var tapAction: GameAction? {
        switch self {
        case .weapon: .nextWeapon
        case .grenade: .slot4
        case .reload: .reload
        default: nil
        }
    }
}

extension AppSettings {
    /// Where a touch button sits, as a fraction of the screen.
    /// Left-handed play mirrors the layout from side to side.
    func touchPoint(_ control: TouchControl) -> CGPoint {
        let p = touchLayout[control.rawValue] ?? control.defaultPoint
        return leftHanded ? CGPoint(x: 1 - p.x, y: p.y) : p
    }

    /// Stores a point picked on screen, undoing the mirror so it survives switching hands.
    func setTouchPoint(_ point: CGPoint, for control: TouchControl) {
        touchLayout[control.rawValue] = leftHanded ? CGPoint(x: 1 - point.x, y: point.y) : point
    }
}

#if os(iOS)
/// On-screen controls for iPhone and iPad: a floating joystick on the left, look by dragging on the right,
/// and buttons that can be moved anywhere in Settings.
struct TouchControlsView: View {
    let session: GameSession
    @Environment(AppSettings.self) private var settings
    @State private var radioOpen = false

    var body: some View {
        GeometryReader { proxy in
            let scale = CGFloat(settings.touchControlScale)
            let opacity = settings.touchControlOpacity
            ZStack {
                HStack(spacing: 0) {
                    if settings.leftHanded {
                        LookArea { delta in session.input.touchLook += lookScale(delta) }
                        JoystickArea { session.input.touchMove = $0 }
                            .frame(width: proxy.size.width * 0.42)
                    } else {
                        JoystickArea { session.input.touchMove = $0 }
                            .frame(width: proxy.size.width * 0.42)
                        LookArea { delta in session.input.touchLook += lookScale(delta) }
                    }
                }
                let insets = Self.windowInsets
                ForEach(TouchControl.allCases) { control in
                    if isShown(control) {
                        button(for: control, scale: scale, opacity: opacity)
                            .position(Self.place(control, at: settings.touchPoint(control), in: proxy.size, insets: insets, scale: scale))
                    }
                }
                if session.isEditing {
                    // The weapon button moves forward through the blocks; this one goes back.
                    let weapon = settings.touchPoint(.weapon)
                    Button { session.input.tap(.previousWeapon) } label: {
                        Image(systemName: "chevron.left.square.fill")
                            .font(.system(size: 30 * scale, weight: .bold))
                            .foregroundStyle(.white.opacity(opacity))
                            .padding(6)
                            .background(.black.opacity(0.35 * opacity), in: PixelCornerShape(step: 2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("editor.previousBlock"))
                    .position(x: weapon.x * proxy.size.width + (weapon.x > 0.5 ? -62 : 62) * scale, y: weapon.y * proxy.size.height)
                }
                if radioOpen {
                    RadioPicker { message in
                        session.sendRadio(message)
                        radioOpen = false
                    }
                    .position(x: settings.touchPoint(.radio).x * proxy.size.width + (settings.leftHanded ? -120 : 120), y: proxy.size.height * 0.42)
                    .transition(.opacity)
                }
            }
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.15), value: radioOpen)
    }

    /// The stick and look areas run to the edges, but the buttons stay clear of the Dynamic Island and the corners.
    private static var windowInsets: UIEdgeInsets {
        let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
        return scene?.keyWindow?.safeAreaInsets ?? .zero
    }

    static func place(_ control: TouchControl, at point: CGPoint, in size: CGSize, insets: UIEdgeInsets, scale: CGFloat) -> CGPoint {
        let half = control.baseSize * scale / 2 + 4
        let minX = insets.left + half, maxX = size.width - insets.right - half
        let minY = insets.top + half, maxY = size.height - insets.bottom - half
        guard minX < maxX, minY < maxY else { return CGPoint(x: point.x * size.width, y: point.y * size.height) }
        return CGPoint(x: min(max(point.x * size.width, minX), maxX), y: min(max(point.y * size.height, minY), maxY))
    }

    private func isShown(_ control: TouchControl) -> Bool {
        switch control {
        case .scoreboard: session.config.mode.hasBots
        case .radio: session.config.mode.hasTeams
        case .buy: session.config.mode != .aimLab && session.config.mode != .armsRace
        case .use: session.config.mode.isRoundBased || session.mission != nil || session.isEditing
        default: true
        }
    }

    @ViewBuilder private func button(for control: TouchControl, scale: CGFloat, opacity: Double) -> some View {
        let size = control.baseSize * scale
        switch control {
        case .fire:
            FireButton(size: size, opacity: opacity, input: session.input) { delta in session.input.touchLook += lookScale(delta) }
        case .pause:
            TouchButton(control: control, size: size, opacity: opacity) { session.togglePause() }
        case .buy:
            TouchButton(control: control, size: size, opacity: opacity) { session.toggleBuy() }
        case .radio:
            TouchButton(control: control, size: size, opacity: opacity) { radioOpen.toggle() }
        default:
            if let held = control.heldAction {
                HoldButton(control: control, size: size, opacity: opacity, action: held, input: session.input)
            } else if let tap = control.tapAction {
                TouchButton(control: control, size: size, opacity: opacity) { session.input.tap(tap) }
            }
        }
    }

    private func lookScale(_ delta: CGSize) -> Vec2 {
        let degreesPerPoint = 0.22 * settings.mouseSensitivity / 2.5
        let radians = Float(degreesPerPoint * .pi / 180)
        return Vec2(Float(delta.width) * radians, -Float(delta.height) * radians * (settings.invertY ? -1 : 1))
    }
}

/// Radio lines to tap, for touch screens without number keys.
private struct RadioPicker: View {
    let onPick: (RadioMessage) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach([RadioMessage.followMe, .holdPosition, .goA, .goB, .needBackup, .enemySpotted, .affirmative], id: \.self) { message in
                Button { onPick(message) } label: {
                    Text(LocalizedStringKey(message.textKey))
                        .font(.system(.callout, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(.black.opacity(0.55), in: PixelCornerShape(step: 2))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 210)
    }
}

/// Moves the touch buttons by dragging them; positions are saved for this device.
struct TouchLayoutEditor: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var dragging: TouchControl?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [Palette.night, Palette.ink], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                GridPattern().stroke(Color.white.opacity(0.05), lineWidth: 1).ignoresSafeArea()
                VStack(spacing: 10) {
                    Text("settings.touchLayout.help")
                        .font(.system(.callout, design: .rounded, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    HStack(spacing: 10) {
                        Button("settings.touchLayout.reset") { settings.touchLayout = [:] }
                            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
                        Button("common.done") { dismiss() }
                            .buttonStyle(VoxelButtonStyle(kind: .primary, compact: true))
                    }
                    .frame(maxWidth: 360)
                }
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.3)
                ForEach(TouchControl.allCases) { control in
                    let p = settings.touchPoint(control)
                    let size = control.baseSize * CGFloat(settings.touchControlScale)
                    Image(systemName: control.symbol)
                        .font(.system(size: size * 0.38, weight: .bold))
                        .foregroundStyle(dragging == control ? Palette.ink : .white)
                        .frame(width: size, height: size)
                        .background(dragging == control ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.white.opacity(0.15)), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 2))
                        .position(x: p.x * proxy.size.width, y: p.y * proxy.size.height)
                        .accessibilityLabel(Text(LocalizedStringKey(control.titleKey)))
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    dragging = control
                                    let x = min(0.97, max(0.03, value.location.x / proxy.size.width))
                                    let y = min(0.95, max(0.05, value.location.y / proxy.size.height))
                                    settings.setTouchPoint(CGPoint(x: x, y: y), for: control)
                                }
                                .onEnded { _ in dragging = nil }
                        )
                }
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
    }
}

private struct JoystickArea: View {
    let onChange: (Vec2) -> Void
    @State private var origin: CGPoint?
    @State private var knob: CGPoint = .zero
    /// Goes false on its own when the system cancels the touch, which `onEnded` never hears about.
    @GestureState private var touching = false
    private let radius: CGFloat = 60

    var body: some View {
        ZStack {
            Color.clear.contentShape(Rectangle())
            if let origin {
                Circle().stroke(.white.opacity(0.35), lineWidth: 3).frame(width: radius * 2, height: radius * 2).position(origin)
                Circle().fill(.white.opacity(0.4)).frame(width: 54, height: 54).position(x: origin.x + knob.x, y: origin.y + knob.y)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("touch.move"))
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($touching) { _, state, _ in state = true }
                .onChanged { value in
                    if origin == nil { origin = value.startLocation }
                    guard let origin else { return }
                    var d = CGPoint(x: value.location.x - origin.x, y: value.location.y - origin.y)
                    let len = hypot(d.x, d.y)
                    if len > radius { d = CGPoint(x: d.x / len * radius, y: d.y / len * radius) }
                    knob = d
                    onChange(Vec2(Float(d.x / radius), Float(-d.y / radius)))
                }
        )
        .onChange(of: touching) { _, down in if !down { release() } }
        // Pausing or opening the buy menu removes the controls mid-stride: the player must not walk on alone.
        .onDisappear { release() }
    }

    private func release() {
        origin = nil
        knob = .zero
        onChange(.zero)
    }
}

private struct LookArea: View {
    let onDelta: (CGSize) -> Void
    @State private var last: CGPoint?
    @GestureState private var touching = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(Text("touch.look"))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($touching) { _, state, _ in state = true }
                    .onChanged { value in
                        if let last { onDelta(CGSize(width: value.location.x - last.x, height: value.location.y - last.y)) }
                        last = value.location
                    }
            )
            // A cancelled drag must not make the next one jump from where this one stopped.
            .onChange(of: touching) { _, down in if !down { last = nil } }
    }
}

private struct TouchButton: View {
    let control: TouchControl
    let size: CGFloat
    let opacity: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: control.symbol)
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(.black.opacity(0.35), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .opacity(opacity)
        .accessibilityLabel(Text(LocalizedStringKey(control.titleKey)))
    }
}

private struct HoldButton: View {
    let control: TouchControl
    let size: CGFloat
    let opacity: Double
    let action: GameAction
    let input: InputManager
    /// Resets by itself when the system cancels the touch, which `onEnded` never hears about.
    @GestureState private var pressed = false

    var body: some View {
        Image(systemName: control.symbol)
            .font(.system(size: size * 0.38, weight: .bold))
            .foregroundStyle(pressed ? Palette.ink : .white)
            .frame(width: size, height: size)
            .background(pressed ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.black.opacity(0.35)), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 2))
            .opacity(opacity)
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringKey(control.titleKey)))
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($pressed) { _, state, _ in state = true }
            )
            .onChange(of: pressed) { _, down in
                if down {
                    input.touchHeld.insert(action)
                    Haptics.tap(.light)
                } else {
                    input.touchHeld.remove(action)
                }
            }
            .onDisappear { input.touchHeld.remove(action) }
    }
}

/// Large fire button; dragging while holding it also aims.
private struct FireButton: View {
    let size: CGFloat
    let opacity: Double
    let input: InputManager
    let onLook: (CGSize) -> Void
    /// Resets by itself when the system cancels the touch, so the trigger never stays held.
    @GestureState private var pressed = false
    @State private var last: CGPoint?

    var body: some View {
        Image(systemName: "flame.fill")
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(pressed ? Palette.ink : .white)
            .frame(width: size, height: size)
            .background(pressed ? AnyShapeStyle(Palette.danger.gradient) : AnyShapeStyle(Palette.danger.opacity(0.4)), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 3))
            .opacity(opacity)
            .accessibilityElement()
            .accessibilityLabel(Text("touch.fire"))
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($pressed) { _, state, _ in state = true }
                    .onChanged { value in
                        if let last { onLook(CGSize(width: value.location.x - last.x, height: value.location.y - last.y)) }
                        last = value.location
                    }
            )
            .onChange(of: pressed) { _, down in
                if down {
                    input.touchHeld.insert(.fire)
                    // The shot taps the engine itself; waking it here keeps the first one on time.
                    Haptics.prepare()
                } else {
                    last = nil
                    input.touchHeld.remove(.fire)
                }
            }
            .onDisappear { input.touchHeld.remove(.fire) }
    }
}
#endif
