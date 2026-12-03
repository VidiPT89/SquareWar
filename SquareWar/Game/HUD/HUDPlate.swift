//
//  HUDPlate.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// How dark the plates behind HUD panels are: much darker with the high contrast option.
enum HUDPlate {
    @MainActor static func alpha(_ base: Double) -> Double {
        AppSettings.shared.highContrastHUD ? max(0.85, base) : base
    }
}
