//
//  StatsView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Lifetime statistics from training and aim sessions.
struct StatsView: View {
    @State private var store = StatsStore.shared
    @State private var confirmReset = false

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        let s = store.stats
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionHeader(key: "stats.combat")
                LazyVGrid(columns: columns, spacing: 10) {
                    StatTile(title: "stats.kills", value: "\(s.kills)", symbol: "scope")
                    StatTile(title: "stats.accuracy", value: percent(s.accuracy), symbol: "target")
                    StatTile(title: "stats.headshots", value: percent(s.headshotRate), symbol: "person.crop.circle.badge.exclamationmark")
                    StatTile(title: "stats.shots", value: "\(s.shots)", symbol: "flame.fill")
                    StatTile(title: "stats.damage", value: "\(s.damage)", symbol: "bolt.fill")
                    StatTile(title: "stats.wallbangs", value: "\(s.wallbangs)", symbol: "square.stack.3d.up.fill")
                }
                SectionHeader(key: "stats.aimLab")
                LazyVGrid(columns: columns, spacing: 10) {
                    StatTile(title: "stats.bestScore", value: "\(s.aimBestScore)", symbol: "trophy.fill")
                    StatTile(title: "stats.bestAccuracy", value: percent(s.aimBestAccuracy), symbol: "scope")
                    StatTile(title: "stats.reaction", value: s.averageReaction > 0 ? "\(Int(s.averageReaction * 1000)) ms" : "–", symbol: "timer")
                }
                SectionHeader(key: "stats.other")
                LazyVGrid(columns: columns, spacing: 10) {
                    StatTile(title: "stats.favourite", value: s.favouriteWeapon.map { WeaponDatabase.displayName(forKey: $0) } ?? "–", symbol: "star.fill")
                    StatTile(title: "stats.grenades", value: "\(s.grenadesThrown)", symbol: "circle.circle.fill")
                    StatTile(title: "stats.glass", value: "\(s.glassBroken)", symbol: "square.split.diagonal.2x2.fill")
                    StatTile(title: "stats.time", value: duration(s.trainingSeconds), symbol: "clock.fill")
                    StatTile(title: "stats.sessions", value: "\(s.aimSessions)", symbol: "repeat")
                }
                Button("stats.reset", role: .destructive) { confirmReset = true }
                    .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
                    .confirmationDialog("stats.reset.confirm", isPresented: $confirmReset) {
                        Button("stats.reset", role: .destructive) { store.reset() }
                    }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    private func duration(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }
}

struct StatTile: View {
    let title: LocalizedStringKey
    let value: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).font(.caption.weight(.bold)).foregroundStyle(Palette.amber)
            Text(verbatim: value)
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 3))
        .accessibilityElement(children: .combine)
    }
}
