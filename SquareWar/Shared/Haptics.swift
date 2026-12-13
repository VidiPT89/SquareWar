//
//  Haptics.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

#if os(iOS)
import UIKit

/// Taps of the Taptic Engine, with one generator per strength kept ready.
/// A new generator for every shot made the engine start cold each time, which stalled the frame
/// that fired, so automatic weapons stuttered.
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)

    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1) {
        guard AppSettings.shared.haptics else { return }
        let generator = switch style {
        case .heavy, .rigid: heavy
        case .medium: medium
        default: light
        }
        generator.impactOccurred(intensity: intensity)
        generator.prepare()
    }

    /// Wakes the engine before a burst, for example when the fire button goes down.
    static func prepare() {
        guard AppSettings.shared.haptics else { return }
        light.prepare()
    }
}
#endif
