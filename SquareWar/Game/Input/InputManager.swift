//
//  InputManager.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import GameController
import simd
#if os(macOS)
import AppKit
import Carbon.HIToolbox
#endif

enum GameAction: String, Hashable, CaseIterable {
    case fire, aim, jump, crouch, walk, reload
    case slot1, slot2, slot3, slot4, slot5
    case lastWeapon, nextWeapon, previousWeapon
    case drop, use, inspect, buy, nightVision, scoreboard, pause
    case radio1, radio2, radio3, spray
}

/// Input gathered for one frame from keyboard, mouse, touch and game controllers.
struct InputFrame {
    var move = Vec2.zero
    /// Look change in radians (yaw, pitch).
    var look = Vec2.zero
    var held: Set<GameAction> = []
    var pressed: Set<GameAction> = []
    var released: Set<GameAction> = []

    func isHeld(_ a: GameAction) -> Bool { held.contains(a) }
    func wasPressed(_ a: GameAction) -> Bool { pressed.contains(a) }
}

/// Collects every input source into an `InputFrame`. On macOS it also captures the mouse while playing;
/// on iPad a hardware mouse is read through GameController with the pointer locked.
final class InputManager {
    var onPause: (() -> Void)?
    var onBuyToggle: (() -> Void)?

    // Touch controls write here (iOS).
    var touchMove = Vec2.zero
    var touchLook = Vec2.zero
    var touchHeld: Set<GameAction> = []
    private var touchTapped: Set<GameAction> = []

    private var previousHeld: Set<GameAction> = []
    private var wheelSteps = 0
    private var hardwareMouseLook = Vec2.zero
    private var hardwareMouseButtons: Set<Int> = []
    private var mouseObserver: NSObjectProtocol?
    #if os(iOS)
    private let gyro = GyroAim()
    #endif

    #if os(macOS)
    private var keysDown: Set<UInt16> = []
    private var mouseLook = Vec2.zero
    private var mouseButtons: Set<Int> = []
    private var monitors: [Any] = []
    private(set) var captured = false
    private var resignObserver: NSObjectProtocol?
    #endif

    private var bindings: KeyBindings { AppSettings.shared.keyBindings }

    /// Momentary press from a touch button (switch weapon, reload).
    func tap(_ action: GameAction) { touchTapped.insert(action) }

    func start() {
        observeMice()
        #if os(iOS)
        if AppSettings.shared.gyroAim { gyro.start() }
        #endif
        #if os(macOS)
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.keyDown, .keyUp, .flagsChanged, .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
                                           .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp, .scrollWheel]
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }) {
            monitors.append(monitor)
        }
        resignObserver = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.captured else { return }
                self.onPause?()
            }
        }
        #endif
    }

    func stop() {
        if let mouseObserver { NotificationCenter.default.removeObserver(mouseObserver) }
        mouseObserver = nil
        for mouse in GCMouse.mice() { detach(mouse) }
        #if os(iOS)
        gyro.stop()
        #endif
        #if os(macOS)
        release()
        for m in monitors { NSEvent.removeMonitor(m) }
        monitors.removeAll()
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        #endif
    }

    // MARK: Hardware mouse through GameController (iPad)

    private func observeMice() {
        #if os(iOS)
        for mouse in GCMouse.mice() { attach(mouse) }
        mouseObserver = NotificationCenter.default.addObserver(forName: .GCMouseDidConnect, object: nil, queue: .main) { [weak self] note in
            let mouse = note.object as? GCMouse
            nonisolated(unsafe) let sendable = mouse
            MainActor.assumeIsolated {
                if let sendable { self?.attach(sendable) }
            }
        }
        #endif
    }

    private func attach(_ mouse: GCMouse) {
        guard let input = mouse.mouseInput else { return }
        input.mouseMovedHandler = { [weak self] _, dx, dy in
            Task { @MainActor in self?.hardwareMouseLook += Vec2(dx, -dy) }
        }
        let buttons: [(GCControllerButtonInput?, Int)] = [(input.leftButton, 0), (input.rightButton, 1), (input.middleButton, 2)]
            + (input.auxiliaryButtons ?? []).enumerated().map { ($1, $0 + 3) }
        for (button, number) in buttons {
            button?.pressedChangedHandler = { [weak self] _, _, pressed in
                Task { @MainActor in
                    if pressed { self?.hardwareMouseButtons.insert(number) } else { self?.hardwareMouseButtons.remove(number) }
                }
            }
        }
        input.scroll.valueChangedHandler = { [weak self] _, _, y in
            Task { @MainActor in
                if y > 0.5 { self?.wheelSteps -= 1 } else if y < -0.5 { self?.wheelSteps += 1 }
            }
        }
    }

    private func detach(_ mouse: GCMouse) {
        guard let input = mouse.mouseInput else { return }
        input.mouseMovedHandler = nil
        input.leftButton.pressedChangedHandler = nil
        input.rightButton?.pressedChangedHandler = nil
        input.middleButton?.pressedChangedHandler = nil
        input.scroll.valueChangedHandler = nil
    }

    // MARK: Mouse capture (macOS)

    #if os(macOS)
    func capture() {
        guard !captured else { return }
        captured = true
        CGAssociateMouseAndMouseCursorPosition(0)
        NSCursor.hide()
        mouseLook = .zero
        keysDown.removeAll()
        mouseButtons.removeAll()
    }

    func release() {
        guard captured else { return }
        captured = false
        CGAssociateMouseAndMouseCursorPosition(1)
        NSCursor.unhide()
        keysDown.removeAll()
        mouseButtons.removeAll()
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        switch event.type {
        case .keyDown:
            if event.modifierFlags.contains(.command) { return event }
            if event.keyCode == UInt16(kVK_Escape) {
                if !event.isARepeat { onPause?() }
                return nil
            }
            if let buyKey = bindings.key(for: .buy).macKeyCode, event.keyCode == buyKey && !event.isARepeat {
                onBuyToggle?()
                return captured ? nil : event
            }
            guard captured else { return event }
            keysDown.insert(event.keyCode)
            return nil
        case .keyUp:
            guard captured else { return event }
            keysDown.remove(event.keyCode)
            return nil
        case .flagsChanged:
            guard captured else { return event }
            let flags = event.modifierFlags
            setKey(UInt16(kVK_Shift), flags.contains(.shift))
            setKey(UInt16(kVK_Control), flags.contains(.control))
            setKey(UInt16(kVK_Option), flags.contains(.option))
            setKey(UInt16(kVK_CapsLock), flags.contains(.capsLock))
            return nil
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            guard captured else { return event }
            mouseLook += Vec2(Float(event.deltaX), Float(event.deltaY))
            return nil
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            guard captured else { return event }
            mouseButtons.insert(event.buttonNumber)
            return nil
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            mouseButtons.remove(event.buttonNumber)
            return captured ? nil : event
        case .scrollWheel:
            guard captured else { return event }
            if event.scrollingDeltaY > 0.5 { wheelSteps -= 1 } else if event.scrollingDeltaY < -0.5 { wheelSteps += 1 }
            return nil
        default:
            return event
        }
    }

    private func setKey(_ code: UInt16, _ down: Bool) {
        if down { keysDown.insert(code) } else { keysDown.remove(code) }
    }
    #endif

    // MARK: Polling

    func poll(dt: Float, sensitivity: Float, invertY: Bool) -> InputFrame {
        var frame = InputFrame()
        var held: Set<GameAction> = touchHeld
        var move = touchMove
        var look = touchLook
        touchLook = .zero
        let binds = bindings
        // 0.022° per point of mouse travel at sensitivity 1, the classic yaw factor.
        let mouseScale = 0.022 * Float.pi / 180 * sensitivity
        var pressedKeys: Set<KeyID> = []

        #if os(macOS)
        if captured {
            for code in keysDown { if let key = KeyID.mac(keyCode: code) { pressedKeys.insert(key) } }
            for b in mouseButtons { if let key = KeyID.mouse(button: b) { pressedKeys.insert(key) } }
            look += Vec2(mouseLook.x * mouseScale, -mouseLook.y * mouseScale * (invertY ? -1 : 1))
        }
        mouseLook = .zero
        #else
        if let keyboard = GCKeyboard.coalesced?.keyboardInput {
            for key in KeyID.allCases {
                if let code = key.gcKeyCode, keyboard.button(forKeyCode: code)?.isPressed == true { pressedKeys.insert(key) }
            }
            if keyboard.button(forKeyCode: .escape)?.isPressed == true { held.insert(.pause) }
        }
        for b in hardwareMouseButtons { if let key = KeyID.mouse(button: b) { pressedKeys.insert(key) } }
        look += Vec2(hardwareMouseLook.x * mouseScale, hardwareMouseLook.y * mouseScale * (invertY ? -1 : 1))
        if AppSettings.shared.gyroAim {
            gyro.start()
            look += gyro.take() * Float(AppSettings.shared.gyroSensitivity) * Vec2(1, invertY ? -1 : 1)
        } else {
            gyro.stop()
        }
        #endif
        hardwareMouseLook = .zero

        if pressedKeys.contains(binds.key(for: .forward)) { move.y += 1 }
        if pressedKeys.contains(binds.key(for: .back)) { move.y -= 1 }
        if pressedKeys.contains(binds.key(for: .right)) { move.x += 1 }
        if pressedKeys.contains(binds.key(for: .left)) { move.x -= 1 }
        for action in BindableAction.allCases {
            guard let gameAction = action.gameAction else { continue }
            let key = binds.key(for: action)
            if key != .none && pressedKeys.contains(key) { held.insert(gameAction) }
        }
        #if os(iOS)
        if pressedKeys.contains(binds.key(for: .buy)) { held.insert(.buy) }
        #else
        held.remove(.buy)
        #endif

        // Game controllers
        if let pad = GCController.current?.extendedGamepad {
            let dead = Float(AppSettings.shared.stickDeadZone)
            /// Past the dead zone the stick is rescaled so it still reaches full speed.
            func shaped(_ v: Vec2) -> Vec2 {
                let length = simd_length(v)
                guard length > dead else { return .zero }
                return v / length * min(1, (length - dead) / max(0.01, 1 - dead))
            }
            move += shaped(Vec2(pad.leftThumbstick.xAxis.value, pad.leftThumbstick.yAxis.value))
            let r = shaped(Vec2(pad.rightThumbstick.xAxis.value, pad.rightThumbstick.yAxis.value))
            if r != .zero {
                let curve = r * simd_length(r)
                look += Vec2(curve.x, curve.y * (invertY ? -1 : 1)) * dt * 3.2 * (sensitivity / 2.5) * Float(AppSettings.shared.stickSensitivity)
            }
            for action in BindableAction.allCases {
                guard let gameAction = action.gameAction else { continue }
                if binds.button(for: action).isPressed(on: pad) { held.insert(gameAction) }
            }
            if pad.buttonMenu.isPressed { held.insert(.pause) }
        }

        if simd_length(move) > 1 { move = simd_normalize(move) }
        frame.move = move
        frame.look = look
        frame.held = held
        frame.pressed = held.subtracting(previousHeld).union(touchTapped)
        frame.released = previousHeld.subtracting(held)
        if wheelSteps != 0 {
            let wheelKey: KeyID = wheelSteps > 0 ? .wheelDown : .wheelUp
            for action in BindableAction.allCases where binds.key(for: action) == wheelKey {
                if let a = action.gameAction { frame.pressed.insert(a) }
            }
        }
        wheelSteps = 0
        touchTapped.removeAll()
        previousHeld = held
        return frame
    }
}
