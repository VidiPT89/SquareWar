//
//  PointerLock.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

#if os(iOS)
import UIKit
import ObjectiveC

/// Locks and hides the hardware pointer on iPad while playing, so the mouse turns the camera
/// without leaving the screen. iPadOS asks the window's root view controller, which SwiftUI owns,
/// so that controller gets a small runtime subclass that answers from `wanted`.
enum PointerLock {
    @MainActor static var wanted = false

    @MainActor static func update(window: UIWindow?) {
        guard UIDevice.current.userInterfaceIdiom == .pad, let root = window?.rootViewController else { return }
        install(on: root)
        root.setNeedsUpdateOfPrefersPointerLocked()
    }

    @MainActor private static func install(on controller: UIViewController) {
        let base: AnyClass = type(of: controller)
        let baseName = NSStringFromClass(base)
        guard !baseName.hasPrefix("SquareWarPointerLock_") else { return }
        let name = "SquareWarPointerLock_" + baseName
        var subclass: AnyClass? = NSClassFromString(name)
        if subclass == nil, let created = objc_allocateClassPair(base, name, 0) {
            let selector = #selector(getter: UIViewController.prefersPointerLocked)
            if let method = class_getInstanceMethod(base, selector) {
                let block: @convention(block) (AnyObject) -> Bool = { _ in MainActor.assumeIsolated { PointerLock.wanted } }
                class_addMethod(created, selector, imp_implementationWithBlock(block), method_getTypeEncoding(method))
            }
            objc_registerClassPair(created)
            subclass = created
        }
        if let subclass { object_setClass(controller, subclass) }
    }
}

/// Invisible view that keeps the lock in step with the game.
struct PointerLockAnchor: UIViewRepresentable {
    let locked: Bool

    func makeUIView(context: Context) -> AnchorView { AnchorView() }

    func updateUIView(_ view: AnchorView, context: Context) {
        PointerLock.wanted = locked
        PointerLock.update(window: view.window)
    }

    static func dismantleUIView(_ view: AnchorView, coordinator: ()) {
        PointerLock.wanted = false
        PointerLock.update(window: view.window)
    }

    final class AnchorView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            PointerLock.update(window: window)
        }
    }
}
#endif
