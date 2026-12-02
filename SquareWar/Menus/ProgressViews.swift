//
//  ProgressViews.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// The ten lessons of the training campaign.
struct TrainingView: View {
    @Environment(AppRouter.self) private var router
    private var progress: Progression { Progression.shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("training.intro")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(MissionID.allCases) { mission in
                    let stars = progress.missionStars(mission)
                    let unlocked = mission.number == 1 || progress.missionStars(MissionID.allCases[mission.number - 2]) > 0
                    Button {
                        guard unlocked else { AudioEngine.shared.play(.deny); return }
                        AudioEngine.shared.play(.uiClick)
                        router.start(mission.config)
                    } label: {
                        HStack(spacing: 12) {
                            Text(verbatim: "\(mission.number)")
                                .font(.system(.title3, design: .rounded, weight: .heavy))
                                .frame(width: 34, height: 34)
                                .foregroundStyle(stars > 0 ? Palette.ink : .primary)
                                .background(stars > 0 ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.primary.opacity(0.08)), in: PixelCornerShape(step: 3))
                            VStack(alignment: .leading, spacing: 2) {
                                Label(LocalizedStringKey(mission.titleKey), systemImage: mission.symbol)
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                Text(LocalizedStringKey(mission.detailKey))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            if unlocked { StarRow(count: stars) } else { Image(systemName: "lock.fill").foregroundStyle(.secondary) }
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.04), in: PixelCornerShape(step: 4))
                        .opacity(unlocked ? 1 : 0.55)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(Text(String(format: L10n.string("training.stars"), stars)))
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

struct StarRow: View {
    let count: Int
    var max = 3

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max, id: \.self) { i in
                Image(systemName: i < count ? "star.fill" : "star")
                    .foregroundStyle(i < count ? Palette.gold : .secondary)
            }
        }
        .font(.caption)
        .accessibilityHidden(true)
    }
}

/// Level, unlocks, challenges, achievements and map stars.
struct ProfileView: View {
    @Environment(AppSettings.self) private var settings
    private var progress: Progression { Progression.shared }

    var body: some View {
        @Bindable var s = settings
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                levelCard
                SettingCard(title: "profile.name") {
                    TextField("profile.name", text: $s.playerName)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: settings.playerName) { _, new in
                            if new.count > 16 { settings.playerName = String(new.prefix(16)) }
                        }
                }
                SettingCard(title: "profile.challenges") {
                    ForEach(progress.data.daily + progress.data.weekly) { challenge in
                        ChallengeRow(challenge: challenge)
                    }
                }
                SettingCard(title: "profile.skins") {
                    unlockGrid(WeaponSkin.allCases, selected: progress.selectedSkin, level: progress.level,
                               unlock: \.unlockLevel, title: \.titleKey) { skin in
                        SkinSwatch(skin: skin).frame(width: 24, height: 24)
                    } select: { progress.select(skin: $0) }
                }
                SettingCard(title: "profile.styles") {
                    unlockGrid(TeamStyle.allCases, selected: progress.selectedStyle, level: progress.level,
                               unlock: \.unlockLevel, title: \.titleKey) { style in
                        HStack(spacing: 2) {
                            ForEach([Team.terrorist, .counterTerrorist], id: \.self) { team in
                                let c = style.colors(for: team)?.uniform ?? (team == .terrorist ? Vec3(0.55, 0.24, 0.18) : Vec3(0.22, 0.34, 0.55))
                                Rectangle().fill(Color(red: Double(c.x), green: Double(c.y), blue: Double(c.z)))
                            }
                        }
                        .frame(width: 24, height: 24)
                        .clipShape(PixelCornerShape(step: 2))
                    } select: { progress.select(style: $0) }
                }
                SettingCard(title: "profile.sprays") {
                    unlockGrid(SprayPattern.allCases, selected: progress.selectedSpray ?? .square, level: progress.level,
                               unlock: \.unlockLevel, title: \.titleKey) { spray in
                        SprayPreview(pattern: spray).frame(width: 24, height: 24)
                    } select: { progress.select(spray: $0) }
                }
                SettingCard(title: "profile.maps") {
                    ForEach(MapID.allCases.filter { $0 != .aimRange }) { map in
                        HStack {
                            Text(LocalizedStringKey(map.titleKey)).font(.callout)
                            Spacer()
                            StarRow(count: progress.stars(for: map))
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(Text(String(format: L10n.string("training.stars"), progress.stars(for: map))))
                    }
                }
                SettingCard(title: "profile.achievements") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                        ForEach(Achievement.allCases) { a in
                            let done = progress.isUnlocked(a)
                            HStack(spacing: 8) {
                                Image(systemName: a.symbol)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(done ? Palette.gold : .secondary)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(LocalizedStringKey(a.titleKey)).font(.system(.caption, design: .rounded, weight: .heavy))
                                    Text(LocalizedStringKey(a.detailKey)).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(8)
                            .background(done ? Palette.gold.opacity(0.12) : Color.primary.opacity(0.04), in: PixelCornerShape(step: 3))
                            .opacity(done ? 1 : 0.6)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(Text(done ? "profile.unlocked" : "profile.locked"))
                        }
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .onAppear { progress.refreshChallenges() }
    }

    private var levelCard: some View {
        let l = Progression.level(forXP: progress.data.xp)
        return HStack(spacing: 14) {
            Text(verbatim: "\(l.level)")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.ink)
                .frame(width: 64, height: 64)
                .background(Palette.accentGradient, in: PixelCornerShape(step: 5))
            VStack(alignment: .leading, spacing: 6) {
                Text(String(format: L10n.string("profile.level"), l.level, Progression.maxLevel))
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                ProgressView(value: progress.levelProgress).tint(Palette.amber)
                Text(l.needed > 0 ? String(format: L10n.string("profile.xpToNext"), l.needed - l.into) : L10n.string("profile.maxLevel"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 5))
        .accessibilityElement(children: .combine)
    }

    private func unlockGrid<Item: Identifiable & Equatable, Swatch: View>(
        _ items: [Item], selected: Item, level: Int, unlock: KeyPath<Item, Int>, title: KeyPath<Item, String>,
        @ViewBuilder swatch: @escaping (Item) -> Swatch, select: @escaping (Item) -> Void
    ) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
            ForEach(items) { item in
                let open = item[keyPath: unlock] <= level
                Button {
                    guard open else { AudioEngine.shared.play(.deny); return }
                    AudioEngine.shared.play(.uiClick)
                    select(item)
                } label: {
                    VStack(spacing: 4) {
                        swatch(item)
                        Text(LocalizedStringKey(item[keyPath: title])).font(.system(.caption, design: .rounded, weight: .bold)).lineLimit(1)
                        if !open {
                            Label(String(format: L10n.string("profile.unlockAt"), item[keyPath: unlock]), systemImage: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(item == selected ? Palette.amber.opacity(0.18) : Color.primary.opacity(0.04), in: PixelCornerShape(step: 3))
                    .overlay(PixelCornerShape(step: 3).strokeBorder(item == selected ? Palette.amber : .clear, lineWidth: 2))
                    .opacity(open ? 1 : 0.5)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct ChallengeRow: View {
    let challenge: Challenge

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: challenge.done ? "checkmark.circle.fill" : (challenge.weekly ? "calendar" : "sun.max.fill"))
                .foregroundStyle(challenge.done ? Palette.success : Palette.amber)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(LocalizedStringKey(challenge.titleKey)).font(.callout)
                    Text(challenge.weekly ? "profile.weekly" : "profile.daily")
                        .font(.caption2.weight(.heavy))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: Double(min(challenge.progress, challenge.target)), total: Double(challenge.target))
                    .tint(challenge.done ? Palette.success : Palette.amber)
            }
            Text(verbatim: "\(min(challenge.progress, challenge.target))/\(challenge.target)")
                .font(.system(.caption, design: .monospaced, weight: .bold))
            Text(verbatim: "+\(challenge.xp)")
                .font(.system(.caption2, design: .rounded, weight: .heavy))
                .foregroundStyle(Palette.amber)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The 8×8 pixels of a spray.
struct SprayPreview: View {
    let pattern: SprayPattern

    var body: some View {
        Canvas { context, size in
            let cell = size.width / 8
            let c = pattern.color
            for (y, row) in pattern.rows.enumerated() {
                for (x, ch) in row.enumerated() where ch == "#" {
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)),
                                 with: .color(Color(red: Double(c.x), green: Double(c.y), blue: Double(c.z))))
                }
            }
        }
    }
}

/// A 3×3 sample of a weapon finish.
struct SkinSwatch: View {
    let skin: WeaponSkin

    var body: some View {
        Canvas { context, size in
            let cell = size.width / 3
            for y in 0..<3 {
                for x in 0..<3 {
                    let c = skin.color(base: Vec3(0.3, 0.3, 0.32), block: y * 3 + x + 1)
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell + 0.5, height: cell + 0.5)),
                                 with: .color(Color(red: Double(c.x), green: Double(c.y), blue: Double(c.z))))
                }
            }
        }
        .clipShape(PixelCornerShape(step: 2))
        .accessibilityHidden(true)
    }
}
