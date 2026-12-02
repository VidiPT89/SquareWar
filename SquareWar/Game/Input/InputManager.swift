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

enum GameAction: Hashable, CaseIterable {
    case fire, aim, jump, crouch, walk, reload
    case slot1, slot2, slot3, slot4, slot5
    case lastWeapon, nextWeapon, previousWeapon
    case drop, use, inspect, buy, nightVision, scoreboard, pause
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

/// Collects every input source into an `InputFrame`. On macOS it also captures the mouse while playing.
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

    #if os(macOS)
    private var keysDown: Set<UInt16> = []
    private var mouseLook = Vec2.zero
    private var mouseButtons: Set<Int> = []
    private var monitors: [Any] = []
    private(set) var captured = false
    private var resignObserver: NSObjectProtocol?
    #endif

    /// Momentary press from a touch button (switch weapon, reload).
    func tap(_ action: GameAction) { touchTapped.insert(action) }

    func start() {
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
        #if os(macOS)
        release()
        for m in monitors { NSEvent.removeMonitor(m) }
        monitors.removeAll()
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        #endif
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
            if event.keyCode == UInt16(kVK_ANSI_B) && !event.isARepeat {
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

        #if os(macOS)
        if captured {
            let k = keysDown
            func key(_ code: Int) -> Bool { k.contains(UInt16(code)) }
            if key(kVK_ANSI_W) { move.y += 1 }
            if key(kVK_ANSI_S) { move.y -= 1 }
            if key(kVK_ANSI_D) { move.x += 1 }
            if key(kVK_ANSI_A) { move.x -= 1 }
            let map: [(Int, GameAction)] = [
                (kVK_Space, .jump), (kVK_Control, .crouch), (kVK_ANSI_C, .crouch), (kVK_Shift, .walk), (kVK_ANSI_R, .reload),
                (kVK_ANSI_1, .slot1), (kVK_ANSI_2, .slot2), (kVK_ANSI_3, .slot3), (kVK_ANSI_4, .slot4), (kVK_ANSI_5, .slot5),
                (kVK_ANSI_Q, .lastWeapon), (kVK_ANSI_G, .drop), (kVK_ANSI_E, .use), (kVK_ANSI_F, .inspect), (kVK_ANSI_N, .nightVision),
                (kVK_Tab, .scoreboard)
            ]
            for (code, action) in map where key(code) { held.insert(action) }
            if mouseButtons.contains(0) { held.insert(.fire) }
            if mouseButtons.contains(1) { held.insert(.aim) }
            // 0.022° per point of mouse travel at sensitivity 1, the classic yaw factor.
            let scale = 0.022 * Float.pi / 180 * sensitivity
            look += Vec2(mouseLook.x * scale, -mouseLook.y * scale * (invertY ? -1 : 1))
        }
        mouseLook = .zero
        #else
        if let keyboard = GCKeyboard.coalesced?.keyboardInput {
            func key(_ code: GCKeyCode) -> Bool { keyboard.button(forKeyCode: code)?.isPressed ?? false }
            if key(.keyW) { move.y += 1 }
            if key(.keyS) { move.y -= 1 }
            if key(.keyD) { move.x += 1 }
            if key(.keyA) { move.x -= 1 }
            let map: [(GCKeyCode, GameAction)] = [
                (.spacebar, .jump), (.leftControl, .crouch), (.keyC, .crouch), (.leftShift, .walk), (.keyR, .reload),
                (.one, .slot1), (.two, .slot2), (.three, .slot3), (.four, .slot4), (.five, .slot5),
                (.keyQ, .lastWeapon), (.keyG, .drop), (.keyE, .use), (.keyF, .inspect), (.keyN, .nightVision),
                (.keyB, .buy), (.tab, .scoreboard), (.escape, .pause)
            ]
            for (code, action) in map where key(code) { held.insert(action) }
        }
        #endif

        // Game controllers
        if let pad = GCController.current?.extendedGamepad {
            let l = Vec2(pad.leftThumbstick.xAxis.value, pad.leftThumbstick.yAxis.value)
            if simd_length(l) > 0.15 { move += l }
            let r = Vec2(pad.rightThumbstick.xAxis.value, pad.rightThumbstick.yAxis.value)
            if simd_length(r) > 0.12 {
                let curve = r * simd_length(r)
                look += Vec2(curve.x, curve.y * (invertY ? -1 : 1)) * dt * 3.2 * (sensitivity / 2.5)
            }
            if pad.rightTrigger.isPressed { held.insert(.fire) }
            if pad.leftTrigger.isPressed { held.insert(.aim) }
            if pad.buttonA.isPressed { held.insert(.jump) }
            if pad.buttonB.isPressed { held.insert(.crouch) }
            if pad.buttonX.isPressed { held.insert(.reload) }
            if pad.buttonY.isPressed { held.insert(.nextWeapon) }
            if pad.leftShoulder.isPressed { held.insert(.previousWeapon) }
            if pad.rightShoulder.isPressed { held.insert(.slot4) }
            if pad.dpad.up.isPressed { held.insert(.buy) }
            if pad.dpad.down.isPressed { held.insert(.drop) }
            if pad.dpad.left.isPressed { held.insert(.inspect) }
            if pad.dpad.right.isPressed { held.insert(.use) }
            if pad.leftThumbstickButton?.isPressed == true { held.insert(.walk) }
            if pad.buttonMenu.isPressed { held.insert(.pause) }
        }

        if simd_length(move) > 1 { move = simd_normalize(move) }
        frame.move = move
        frame.look = look
        frame.held = held
        frame.pressed = held.subtracting(previousHeld).union(touchTapped)
        frame.released = previousHeld.subtracting(held)
        if wheelSteps > 0 { frame.pressed.insert(.nextWeapon) }
        if wheelSteps < 0 { frame.pressed.insert(.previousWeapon) }
        wheelSteps = 0
        touchTapped.removeAll()
        previousHeld = held
        return frame
    }
}
