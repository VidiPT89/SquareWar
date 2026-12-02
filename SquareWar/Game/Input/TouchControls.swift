//
//  TouchControls.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

#if os(iOS)
/// On-screen controls for iPhone and iPad: a floating joystick on the left, look by dragging on the right,
/// and buttons for every action.
struct TouchControlsView: View {
    let session: GameSession
    @Environment(AppSettings.self) private var settings

    var body: some View {
        GeometryReader { proxy in
            let scale = CGFloat(settings.touchControlScale)
            let opacity = settings.touchControlOpacity
            ZStack {
                HStack(spacing: 0) {
                    JoystickArea { session.input.touchMove = $0 }
                        .frame(width: proxy.size.width * 0.42)
                    LookArea { delta in session.input.touchLook += lookScale(delta) }
                }
                VStack {
                    HStack {
                        TouchButton(symbol: "pause.fill", size: 40 * scale, opacity: opacity) { session.togglePause() }
                        TouchButton(symbol: "cart.fill", size: 40 * scale, opacity: opacity) { session.toggleBuy() }
                        Spacer()
                    }
                    Spacer()
                }
                .padding(.leading, 70)
                .padding(.top, 14)
                VStack {
                    Spacer()
                    HStack(alignment: .bottom, spacing: 12 * scale) {
                        Spacer()
                        VStack(spacing: 12 * scale) {
                            TouchButton(symbol: "arrow.triangle.2.circlepath", size: 46 * scale, opacity: opacity) { session.input.tap(.nextWeapon) }
                            TouchButton(symbol: "arrow.clockwise", size: 46 * scale, opacity: opacity) { session.input.tap(.reload) }
                            HoldButton(symbol: "chevron.down.2", size: 52 * scale, opacity: opacity, action: .crouch, input: session.input)
                        }
                        VStack(spacing: 12 * scale) {
                            TouchButton(symbol: "circle.circle", size: 46 * scale, opacity: opacity) { session.input.tap(.slot4) }
                            HoldButton(symbol: "scope", size: 52 * scale, opacity: opacity, action: .aim, input: session.input)
                            HoldButton(symbol: "arrow.up", size: 58 * scale, opacity: opacity, action: .jump, input: session.input)
                        }
                        FireButton(size: 92 * scale, opacity: opacity, input: session.input) { delta in session.input.touchLook += lookScale(delta) }
                    }
                    .padding(.trailing, 60)
                    .padding(.bottom, 28)
                }
            }
        }
        .ignoresSafeArea()
    }

    private func lookScale(_ delta: CGSize) -> Vec2 {
        let degreesPerPoint = 0.22 * settings.mouseSensitivity / 2.5
        let radians = Float(degreesPerPoint * .pi / 180)
        return Vec2(Float(delta.width) * radians, -Float(delta.height) * radians * (settings.invertY ? -1 : 1))
    }
}

private struct JoystickArea: View {
    let onChange: (Vec2) -> Void
    @State private var origin: CGPoint?
    @State private var knob: CGPoint = .zero
    private let radius: CGFloat = 60

    var body: some View {
        ZStack {
            Color.clear.contentShape(Rectangle())
            if let origin {
                Circle().stroke(.white.opacity(0.35), lineWidth: 3).frame(width: radius * 2, height: radius * 2).position(origin)
                Circle().fill(.white.opacity(0.4)).frame(width: 54, height: 54).position(x: origin.x + knob.x, y: origin.y + knob.y)
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if origin == nil { origin = value.startLocation }
                    guard let origin else { return }
                    var d = CGPoint(x: value.location.x - origin.x, y: value.location.y - origin.y)
                    let len = hypot(d.x, d.y)
                    if len > radius { d = CGPoint(x: d.x / len * radius, y: d.y / len * radius) }
                    knob = d
                    onChange(Vec2(Float(d.x / radius), Float(-d.y / radius)))
                }
                .onEnded { _ in
                    origin = nil
                    knob = .zero
                    onChange(.zero)
                }
        )
    }
}

private struct LookArea: View {
    let onDelta: (CGSize) -> Void
    @State private var last: CGPoint?

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if let last { onDelta(CGSize(width: value.location.x - last.x, height: value.location.y - last.y)) }
                        last = value.location
                    }
                    .onEnded { _ in last = nil }
            )
    }
}

private struct TouchButton: View {
    let symbol: String
    let size: CGFloat
    let opacity: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(.black.opacity(0.35), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .opacity(opacity)
    }
}

private struct HoldButton: View {
    let symbol: String
    let size: CGFloat
    let opacity: Double
    let action: GameAction
    let input: InputManager
    @State private var pressed = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .bold))
            .foregroundStyle(pressed ? Palette.ink : .white)
            .frame(width: size, height: size)
            .background(pressed ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.black.opacity(0.35)), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 2))
            .opacity(opacity)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !pressed { pressed = true; input.touchHeld.insert(action) }
                    }
                    .onEnded { _ in
                        pressed = false
                        input.touchHeld.remove(action)
                    }
            )
    }
}

/// Large fire button; dragging while holding it also aims.
private struct FireButton: View {
    let size: CGFloat
    let opacity: Double
    let input: InputManager
    let onLook: (CGSize) -> Void
    @State private var pressed = false
    @State private var last: CGPoint?

    var body: some View {
        Image(systemName: "flame.fill")
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(pressed ? Palette.ink : .white)
            .frame(width: size, height: size)
            .background(pressed ? AnyShapeStyle(Palette.danger.gradient) : AnyShapeStyle(Palette.danger.opacity(0.4)), in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 3))
            .opacity(opacity)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !pressed { pressed = true; input.touchHeld.insert(.fire) }
                        if let last { onLook(CGSize(width: value.location.x - last.x, height: value.location.y - last.y)) }
                        last = value.location
                    }
                    .onEnded { _ in
                        pressed = false
                        last = nil
                        input.touchHeld.remove(.fire)
                    }
            )
    }
}
#endif
