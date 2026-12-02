//
//  KeyBindings.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import GameController
#if os(macOS)
import Carbon.HIToolbox
#endif

/// Everything the player can bind to a key or a controller button.
enum BindableAction: String, CaseIterable, Codable, Identifiable {
    case forward, back, left, right
    case fire, aim, jump, crouch, walk, reload, use
    case slot1, slot2, slot3, slot4, slot5, lastWeapon, nextWeapon, previousWeapon
    case drop, inspect, buy, nightVision, scoreboard, radio1, radio2, radio3, spray

    var id: String { rawValue }
    var titleKey: String { "bind.\(rawValue)" }

    var gameAction: GameAction? {
        switch self {
        case .forward, .back, .left, .right: nil
        case .fire: .fire
        case .aim: .aim
        case .jump: .jump
        case .crouch: .crouch
        case .walk: .walk
        case .reload: .reload
        case .use: .use
        case .slot1: .slot1
        case .slot2: .slot2
        case .slot3: .slot3
        case .slot4: .slot4
        case .slot5: .slot5
        case .lastWeapon: .lastWeapon
        case .nextWeapon: .nextWeapon
        case .previousWeapon: .previousWeapon
        case .drop: .drop
        case .inspect: .inspect
        case .buy: .buy
        case .nightVision: .nightVision
        case .scoreboard: .scoreboard
        case .radio1: .radio1
        case .radio2: .radio2
        case .radio3: .radio3
        case .spray: .spray
        }
    }
}

/// A physical key or mouse button, independent of the platform's key codes.
enum KeyID: String, CaseIterable, Codable {
    case a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z
    case n0, n1, n2, n3, n4, n5, n6, n7, n8, n9
    case space, tab, shift, control, option, capsLock, returnKey, backspace
    case up, down, left, right
    case mouseLeft, mouseRight, mouseMiddle, mouse4, mouse5, wheelUp, wheelDown
    case none

    var label: String {
        switch self {
        case .n0, .n1, .n2, .n3, .n4, .n5, .n6, .n7, .n8, .n9: String(rawValue.dropFirst())
        case .space: "Space"
        case .tab: "Tab"
        case .shift: "Shift"
        case .control: "Ctrl"
        case .option: "Alt"
        case .capsLock: "Caps"
        case .returnKey: "Return"
        case .backspace: "⌫"
        case .up: "↑"
        case .down: "↓"
        case .left: "←"
        case .right: "→"
        case .mouseLeft: "M1"
        case .mouseRight: "M2"
        case .mouseMiddle: "M3"
        case .mouse4: "M4"
        case .mouse5: "M5"
        case .wheelUp: "Wheel ↑"
        case .wheelDown: "Wheel ↓"
        case .none: "–"
        default: rawValue.uppercased()
        }
    }

    var isMouse: Bool {
        switch self {
        case .mouseLeft, .mouseRight, .mouseMiddle, .mouse4, .mouse5, .wheelUp, .wheelDown: true
        default: false
        }
    }

    /// Mouse button number as reported by the system (0 left, 1 right, 2 middle...).
    var mouseButton: Int? {
        switch self {
        case .mouseLeft: 0
        case .mouseRight: 1
        case .mouseMiddle: 2
        case .mouse4: 3
        case .mouse5: 4
        default: nil
        }
    }

    static func mouse(button: Int) -> KeyID? {
        allCases.first { $0.mouseButton == button }
    }

    #if os(macOS)
    /// Virtual key code on the Mac.
    var macKeyCode: UInt16? {
        let table: [KeyID: Int] = [
            .a: kVK_ANSI_A, .b: kVK_ANSI_B, .c: kVK_ANSI_C, .d: kVK_ANSI_D, .e: kVK_ANSI_E, .f: kVK_ANSI_F, .g: kVK_ANSI_G,
            .h: kVK_ANSI_H, .i: kVK_ANSI_I, .j: kVK_ANSI_J, .k: kVK_ANSI_K, .l: kVK_ANSI_L, .m: kVK_ANSI_M, .n: kVK_ANSI_N,
            .o: kVK_ANSI_O, .p: kVK_ANSI_P, .q: kVK_ANSI_Q, .r: kVK_ANSI_R, .s: kVK_ANSI_S, .t: kVK_ANSI_T, .u: kVK_ANSI_U,
            .v: kVK_ANSI_V, .w: kVK_ANSI_W, .x: kVK_ANSI_X, .y: kVK_ANSI_Y, .z: kVK_ANSI_Z,
            .n0: kVK_ANSI_0, .n1: kVK_ANSI_1, .n2: kVK_ANSI_2, .n3: kVK_ANSI_3, .n4: kVK_ANSI_4, .n5: kVK_ANSI_5,
            .n6: kVK_ANSI_6, .n7: kVK_ANSI_7, .n8: kVK_ANSI_8, .n9: kVK_ANSI_9,
            .space: kVK_Space, .tab: kVK_Tab, .shift: kVK_Shift, .control: kVK_Control, .option: kVK_Option,
            .capsLock: kVK_CapsLock, .returnKey: kVK_Return, .backspace: kVK_Delete,
            .up: kVK_UpArrow, .down: kVK_DownArrow, .left: kVK_LeftArrow, .right: kVK_RightArrow
        ]
        return table[self].map { UInt16($0) }
    }

    static func mac(keyCode: UInt16) -> KeyID? {
        allCases.first { $0.macKeyCode == keyCode }
    }
    #endif

    /// Key code of a hardware keyboard on iPhone and iPad.
    var gcKeyCode: GCKeyCode? {
        let table: [KeyID: GCKeyCode] = [
            .a: .keyA, .b: .keyB, .c: .keyC, .d: .keyD, .e: .keyE, .f: .keyF, .g: .keyG, .h: .keyH, .i: .keyI, .j: .keyJ,
            .k: .keyK, .l: .keyL, .m: .keyM, .n: .keyN, .o: .keyO, .p: .keyP, .q: .keyQ, .r: .keyR, .s: .keyS, .t: .keyT,
            .u: .keyU, .v: .keyV, .w: .keyW, .x: .keyX, .y: .keyY, .z: .keyZ,
            .n0: .zero, .n1: .one, .n2: .two, .n3: .three, .n4: .four, .n5: .five, .n6: .six, .n7: .seven, .n8: .eight, .n9: .nine,
            .space: .spacebar, .tab: .tab, .shift: .leftShift, .control: .leftControl, .option: .leftAlt, .capsLock: .capsLock,
            .returnKey: .returnOrEnter, .backspace: .deleteOrBackspace,
            .up: .upArrow, .down: .downArrow, .left: .leftArrow, .right: .rightArrow
        ]
        return table[self]
    }
}

/// A button of a game controller.
enum PadButton: String, CaseIterable, Codable {
    case buttonA, buttonB, buttonX, buttonY, leftShoulder, rightShoulder, leftTrigger, rightTrigger
    case dpadUp, dpadDown, dpadLeft, dpadRight, leftStick, rightStick, options, none

    var label: String {
        switch self {
        case .buttonA: "A"
        case .buttonB: "B"
        case .buttonX: "X"
        case .buttonY: "Y"
        case .leftShoulder: "LB"
        case .rightShoulder: "RB"
        case .leftTrigger: "LT"
        case .rightTrigger: "RT"
        case .dpadUp: "D↑"
        case .dpadDown: "D↓"
        case .dpadLeft: "D←"
        case .dpadRight: "D→"
        case .leftStick: "L3"
        case .rightStick: "R3"
        case .options: "☰"
        case .none: "–"
        }
    }

    func isPressed(on pad: GCExtendedGamepad) -> Bool {
        switch self {
        case .buttonA: pad.buttonA.isPressed
        case .buttonB: pad.buttonB.isPressed
        case .buttonX: pad.buttonX.isPressed
        case .buttonY: pad.buttonY.isPressed
        case .leftShoulder: pad.leftShoulder.isPressed
        case .rightShoulder: pad.rightShoulder.isPressed
        case .leftTrigger: pad.leftTrigger.isPressed
        case .rightTrigger: pad.rightTrigger.isPressed
        case .dpadUp: pad.dpad.up.isPressed
        case .dpadDown: pad.dpad.down.isPressed
        case .dpadLeft: pad.dpad.left.isPressed
        case .dpadRight: pad.dpad.right.isPressed
        case .leftStick: pad.leftThumbstickButton?.isPressed ?? false
        case .rightStick: pad.rightThumbstickButton?.isPressed ?? false
        case .options: pad.buttonOptions?.isPressed ?? false
        case .none: false
        }
    }
}

/// The keys and buttons bound to each action. Saved as JSON in the user defaults.
struct KeyBindings: Codable, Equatable {
    var keys: [BindableAction: KeyID]
    var pad: [BindableAction: PadButton]

    static let standard = KeyBindings(
        keys: [
            .forward: .w, .back: .s, .left: .a, .right: .d,
            .fire: .mouseLeft, .aim: .mouseRight, .jump: .space, .crouch: .control, .walk: .shift, .reload: .r, .use: .e,
            .slot1: .n1, .slot2: .n2, .slot3: .n3, .slot4: .n4, .slot5: .n5, .lastWeapon: .q,
            .nextWeapon: .wheelDown, .previousWeapon: .wheelUp,
            .drop: .g, .inspect: .f, .buy: .b, .nightVision: .n, .scoreboard: .tab,
            .radio1: .z, .radio2: .x, .radio3: .c, .spray: .t
        ],
        pad: [
            .fire: .rightTrigger, .aim: .leftTrigger, .jump: .buttonA, .crouch: .buttonB, .reload: .buttonX,
            .nextWeapon: .buttonY, .previousWeapon: .leftShoulder, .slot4: .rightShoulder, .buy: .dpadUp,
            .drop: .dpadDown, .inspect: .dpadLeft, .use: .dpadRight, .walk: .leftStick, .scoreboard: .options,
            .radio1: .rightStick
        ]
    )

    func key(for action: BindableAction) -> KeyID { keys[action] ?? .none }
    func button(for action: BindableAction) -> PadButton { pad[action] ?? .none }

    /// Binds a key, taking it away from any other action that had it.
    mutating func bind(_ action: BindableAction, to key: KeyID) {
        for (other, k) in keys where k == key && other != action { keys[other] = KeyID.none }
        keys[action] = key
    }

    mutating func bind(_ action: BindableAction, to button: PadButton) {
        for (other, b) in pad where b == button && other != action { pad[other] = PadButton.none }
        pad[action] = button
    }
}
