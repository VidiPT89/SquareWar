//
//  AboutView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

struct AboutView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                AppIconBadge(size: 104)
                    .padding(.top, 10)
                VoxelLogoView(width: 240)
                Text("about.description")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    InfoPill(symbol: "cube.fill", key: "about.pill.voxel")
                    InfoPill(symbol: "speaker.wave.3.fill", key: "about.pill.audio")
                    InfoPill(symbol: "cpu.fill", key: "about.pill.metal")
                }
                HStack {
                    Text("about.version").font(.callout)
                    Spacer()
                    Text(verbatim: "\(AppInfo.version) (\(AppInfo.build))").font(.system(.callout, design: .monospaced))
                }
                .padding(12)
                .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 3))
                CreditsView()
                Button {
                    AudioEngine.shared.play(.uiClick)
                    router.replaySplash()
                } label: {
                    Label("about.replaySplash", systemImage: "play.rectangle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
            }
        }
        .scrollIndicators(.hidden)
    }
}

private struct InfoPill: View {
    let symbol: String
    let key: LocalizedStringKey

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Palette.amber)
            Text(key).font(.caption2.weight(.semibold)).multilineTextAlignment(.center).lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 74)
        .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 3))
    }
}
