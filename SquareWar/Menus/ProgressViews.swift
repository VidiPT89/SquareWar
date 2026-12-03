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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: L10n.format("a11y.stars", count, max)))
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
                    unlockGrid(WeaponSkin.allCases, selected: progress.selectedSkin,
                               title: \.titleKey) { skin in
                        SkinSwatch(skin: skin).frame(width: 24, height: 24)
                    } select: { progress.select(skin: $0) }
                }
                SettingCard(title: "profile.styles") {
                    unlockGrid(TeamStyle.allCases, selected: progress.selectedStyle,
                               title: \.titleKey) { style in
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
                SettingCard(title: "profile.knives") {
                    unlockGrid(KnifeFinish.allCases, selected: progress.selectedKnife, title: \.titleKey) { knife in
                        KnifeSwatch(finish: knife).frame(width: 24, height: 24)
                    } select: { progress.select(knife: $0) }
                }
                SettingCard(title: "profile.avatars") {
                    unlockGrid(PlayerAvatar.allCases, selected: progress.selectedAvatar, title: \.titleKey) { avatar in
                        AvatarView(avatar: avatar).frame(width: 24, height: 24)
                    } select: { progress.select(avatar: $0) }
                }
                SettingCard(title: "profile.cards") {
                    unlockGrid(PlayerCard.allCases, selected: progress.selectedCard, title: \.titleKey) { card in
                        CardBackground(card: card).frame(width: 64, height: 24).clipShape(PixelCornerShape(step: 2))
                    } select: { progress.select(card: $0) }
                }
                SettingCard(title: "profile.sprays") {
                    unlockGrid(SprayPattern.allCases, selected: progress.selectedSpray ?? .square,
                               title: \.titleKey) { spray in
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
            AvatarView(avatar: progress.selectedAvatar)
                .frame(width: 48, height: 48)
                .padding(8)
                .background(.black.opacity(0.35), in: PixelCornerShape(step: 4))
            Text(verbatim: "\(l.level)")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.ink)
                .frame(width: 64, height: 64)
                .background(Palette.accentGradient, in: PixelCornerShape(step: 5))
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: settings.playerName)
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .foregroundStyle(.white)
                Text(String(format: L10n.string("profile.level"), l.level, Progression.maxLevel))
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                ProgressView(value: progress.levelProgress).tint(Palette.amber)
                Text(l.needed > 0 ? String(format: L10n.string("profile.xpToNext"), l.needed - l.into) : L10n.string("profile.maxLevel"))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }
            .foregroundStyle(.white)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CardBackground(card: progress.selectedCard).clipShape(PixelCornerShape(step: 5)))
        .accessibilityElement(children: .combine)
    }

    private func unlockGrid<Item: Identifiable & Equatable & Unlockable, Swatch: View>(
        _ items: [Item], selected: Item, title: KeyPath<Item, String>,
        @ViewBuilder swatch: @escaping (Item) -> Swatch, select: @escaping (Item) -> Void
    ) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
            ForEach(items) { item in
                let open = progress.isOpen(item)
                Button {
                    guard open else { AudioEngine.shared.play(.deny); return }
                    AudioEngine.shared.play(.uiClick)
                    select(item)
                } label: {
                    VStack(spacing: 4) {
                        swatch(item)
                        Text(LocalizedStringKey(item[keyPath: title])).font(.system(.caption, design: .rounded, weight: .bold)).lineLimit(1)
                        if !open {
                            Group {
                                if item.starsNeeded > 0 {
                                    Label(String(format: L10n.string("profile.unlockStars"), item.starsNeeded), systemImage: "star.fill")
                                } else {
                                    Label(String(format: L10n.string("profile.unlockAt"), item.unlockLevel), systemImage: "lock.fill")
                                }
                            }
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
                .accessibilityValue(Text(open ? "profile.unlocked" : "profile.locked"))
                .accessibilityAddTraits(item == selected ? .isSelected : [])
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

/// A knife finish shown as its blade stripes over the handle colour.
struct KnifeSwatch: View {
    let finish: KnifeFinish

    var body: some View {
        Canvas { context, size in
            let blade = finish.colors?.blade ?? [Vec3(0.72, 0.74, 0.78), Vec3(0.6, 0.62, 0.66)]
            let handle = finish.colors?.handle ?? Vec3(0.18, 0.16, 0.14)
            let cell = size.width / 4
            for i in 0..<3 {
                context.fill(Path(CGRect(x: CGFloat(i) * cell, y: 0, width: cell + 0.5, height: size.height * 0.6)), with: .color(blade[i % blade.count].swiftUI))
            }
            context.fill(Path(CGRect(x: 0, y: size.height * 0.6, width: size.width, height: size.height * 0.4)), with: .color(handle.swiftUI))
            context.fill(Path(CGRect(x: cell * 3, y: 0, width: cell, height: size.height * 0.6)), with: .color(handle.swiftUI))
        }
        .clipShape(PixelCornerShape(step: 2))
        .accessibilityHidden(true)
    }
}

/// The player's 8×8 pixel avatar.
struct AvatarView: View {
    let avatar: PlayerAvatar

    var body: some View {
        Canvas { context, size in
            let cell = size.width / 8
            let (a, b) = avatar.colors
            for (y, row) in avatar.rows.enumerated() {
                for (x, ch) in row.enumerated() where ch != "." {
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell + 0.3, height: cell + 0.3)),
                                 with: .color((ch == "#" ? a : b).swiftUI))
                }
            }
        }
        .accessibilityLabel(Text(LocalizedStringKey(avatar.titleKey)))
    }
}

/// A player card: a diagonal gradient with a few blocks scattered over it.
struct CardBackground: View {
    let card: PlayerCard

    var body: some View {
        let (top, bottom, blocks) = card.colors
        ZStack {
            LinearGradient(colors: [top.swiftUI, bottom.swiftUI], startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                let cell = max(6, size.height / 6)
                for i in 0..<24 {
                    let x = CGFloat(Hash.unit(i, 1, seed: card.rawValue.count)) * size.width
                    let y = CGFloat(Hash.unit(i, 2, seed: card.rawValue.count)) * size.height
                    let opacity = 0.15 + Double(Hash.unit(i, 3, seed: 5)) * 0.35
                    context.fill(Path(CGRect(x: floor(x / cell) * cell, y: floor(y / cell) * cell, width: cell, height: cell)),
                                 with: .color(blocks.swiftUI.opacity(opacity)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension Vec3 {
    /// The same colour for SwiftUI.
    var swiftUI: Color { Color(red: Double(x), green: Double(y), blue: Double(z)) }
}
