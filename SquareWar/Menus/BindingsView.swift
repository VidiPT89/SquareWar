//
//  BindingsView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import GameController
#if os(macOS)
import AppKit
#endif

/// Waits for the next key, mouse button or controller button and binds it to an action.
@Observable
final class BindingCapture {
    enum Target: Equatable { case key(BindableAction), pad(BindableAction) }

    private(set) var target: Target?
    private var timer: Timer?
    #if os(macOS)
    private var monitor: Any?
    #endif
    private var startedAt = Date()

    func begin(_ target: Target) {
        stop()
        self.target = target
        startedAt = Date()
        #if os(macOS)
        if case .key = target {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]) { [weak self] event in
                guard let self else { return event }
                return self.handle(event)
            }
        }
        #endif
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        #if os(macOS)
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        #endif
        target = nil
    }

    private func assign(key: KeyID) {
        guard case .key(let action) = target else { return }
        AppSettings.shared.keyBindings.bind(action, to: key)
        AudioEngine.shared.play(.uiClick)
        stop()
    }

    private func assign(button: PadButton) {
        guard case .pad(let action) = target else { return }
        AppSettings.shared.keyBindings.bind(action, to: button)
        AudioEngine.shared.play(.uiClick)
        stop()
    }

    #if os(macOS)
    private func handle(_ event: NSEvent) -> NSEvent? {
        // Ignore the click that opened the capture.
        guard Date().timeIntervalSince(startedAt) > 0.15 else { return event }
        switch event.type {
        case .keyDown:
            if event.keyCode == 53 { stop(); return nil }      // Esc cancels
            if let key = KeyID.mac(keyCode: event.keyCode) { assign(key: key) }
            return nil
        case .flagsChanged:
            if let key = KeyID.mac(keyCode: event.keyCode) { assign(key: key) }
            return nil
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            if let key = KeyID.mouse(button: event.buttonNumber) { assign(key: key) }
            return nil
        case .scrollWheel:
            if abs(event.scrollingDeltaY) > 0.5 { assign(key: event.scrollingDeltaY > 0 ? .wheelUp : .wheelDown) }
            return nil
        default:
            return event
        }
    }
    #endif

    private func poll() {
        guard let target, Date().timeIntervalSince(startedAt) > 0.25 else { return }
        if Date().timeIntervalSince(startedAt) > 8 { stop(); return }
        switch target {
        case .pad:
            guard let pad = GCController.current?.extendedGamepad ?? GCController.controllers().first?.extendedGamepad else { return }
            if let button = PadButton.allCases.first(where: { $0 != .none && $0.isPressed(on: pad) }) { assign(button: button) }
        case .key:
            #if os(iOS)
            guard let keyboard = GCKeyboard.coalesced?.keyboardInput else { return }
            if keyboard.button(forKeyCode: .escape)?.isPressed == true { stop(); return }
            for key in KeyID.allCases {
                if let code = key.gcKeyCode, keyboard.button(forKeyCode: code)?.isPressed == true { assign(key: key); return }
            }
            #endif
        }
    }
}

/// The list of actions with their key and controller button.
struct BindingsList: View {
    @Environment(AppSettings.self) private var settings
    @State private var capture = BindingCapture()

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("bind.action")
                Spacer()
                Text("bind.keyboard").frame(width: 92)
                Text("bind.controller").frame(width: 72)
            }
            .font(.system(.caption2, design: .rounded, weight: .heavy))
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
            ForEach(BindableAction.allCases, id: \.self) { action in
                HStack {
                    Text(LocalizedStringKey(action.titleKey)).font(.callout)
                    Spacer()
                    bindButton(label: settings.keyBindings.key(for: action).label, active: capture.target == .key(action)) {
                        capture.target == .key(action) ? capture.stop() : capture.begin(.key(action))
                    }
                    .frame(width: 92)
                    .accessibilityLabel(Text(LocalizedStringKey(action.titleKey)) + Text(verbatim: ", ") + Text("bind.keyboard"))
                    .accessibilityValue(Text(verbatim: settings.keyBindings.key(for: action).label))
                    bindButton(label: settings.keyBindings.button(for: action).label, active: capture.target == .pad(action)) {
                        capture.target == .pad(action) ? capture.stop() : capture.begin(.pad(action))
                    }
                    .frame(width: 72)
                    .accessibilityLabel(Text(LocalizedStringKey(action.titleKey)) + Text(verbatim: ", ") + Text("bind.controller"))
                    .accessibilityValue(Text(verbatim: settings.keyBindings.button(for: action).label))
                }
            }
            if capture.target != nil {
                Text("bind.waiting")
                    .font(.caption)
                    .foregroundStyle(Palette.amber)
                    .transition(.opacity)
            }
        }
        .onDisappear { capture.stop() }
        .animation(.easeOut(duration: 0.15), value: capture.target)
    }

    private func bindButton(label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: active ? "…" : label)
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .foregroundStyle(active ? Palette.ink : .primary)
                .background(active ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.primary.opacity(0.08)), in: PixelCornerShape(step: 2))
        }
        .buttonStyle(.plain)
    }
}
