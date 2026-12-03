//
//  CampaignView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Operation Broken Blocks: the ten chapters, each opening once the one before has a star,
/// with the briefing, the goals for each star and the level of the bots.
struct CampaignView: View {
    @Environment(AppRouter.self) private var router
    @State private var selected: CampaignChapter?
    @State private var level: CampaignLevel = .standard
    private var progress: Progression { Progression.shared }

    private var totalStars: Int { CampaignChapter.allCases.map(progress.chapterStars).reduce(0, +) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("campaign.intro")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Label(String(format: L10n.string("campaign.totalStars"), totalStars, CampaignChapter.allCases.count * 3), systemImage: "star.fill")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(Palette.gold)
                }
                ForEach(CampaignChapter.allCases) { chapter in
                    row(chapter)
                    if selected == chapter { briefing(chapter) }
                }
            }
        }
        .scrollIndicators(.hidden)
        .animation(.snappy, value: selected)
        .onAppear {
            // Open the first chapter not yet won.
            if selected == nil {
                selected = CampaignChapter.allCases.first { progress.chapterUnlocked($0) && progress.chapterStars($0) == 0 } ?? .firstContact
            }
        }
    }

    private func row(_ chapter: CampaignChapter) -> some View {
        let stars = progress.chapterStars(chapter)
        let unlocked = progress.chapterUnlocked(chapter)
        return Button {
            guard unlocked else { AudioEngine.shared.play(.deny); return }
            AudioEngine.shared.play(.uiClick)
            selected = selected == chapter ? nil : chapter
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: "\(chapter.number)")
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .frame(width: 34, height: 34)
                    .foregroundStyle(stars > 0 ? Palette.ink : .primary)
                    .background(stars > 0 ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.primary.opacity(0.08)), in: PixelCornerShape(step: 3))
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(chapter.titleKey))
                        .font(.system(.headline, design: .rounded, weight: .bold))
                    Text("\(Text(LocalizedStringKey(chapter.map.titleKey))) · \(Text(chapter.mode.titleKey))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if unlocked { StarRow(count: stars) } else { Image(systemName: "lock.fill").foregroundStyle(.secondary) }
            }
            .padding(10)
            .background(selected == chapter ? Palette.amber.opacity(0.14) : Color.primary.opacity(0.04), in: PixelCornerShape(step: 4))
            .opacity(unlocked ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(unlocked ? Text("") : Text("campaign.locked"))
        .accessibilityAddTraits(selected == chapter ? .isSelected : [])
    }

    private func briefing(_ chapter: CampaignChapter) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey(chapter.briefingKey))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 4) {
                goalLine(1, L10n.string("campaign.goal.win"))
                ForEach(Array(chapter.goals.enumerated()), id: \.offset) { index, goal in
                    goalLine(index + 2, goal.text)
                }
            }
            Picker("campaign.level", selection: $level) {
                ForEach(CampaignLevel.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
            }
            .pickerStyle(.segmented)
            Button {
                AudioEngine.shared.play(.uiClick)
                router.start(chapter.config(level: level))
            } label: {
                Label("campaign.start", systemImage: "play.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(VoxelButtonStyle(kind: .primary))
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 4))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func goalLine(_ star: Int, _ text: String) -> some View {
        HStack(spacing: 6) {
            StarRow(count: star, max: star)
            Text(verbatim: text).font(.caption.weight(.semibold))
        }
    }
}
