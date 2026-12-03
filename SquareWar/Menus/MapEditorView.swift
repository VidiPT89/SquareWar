//
//  MapEditorView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import UniformTypeIdentifiers

/// The maps made in the editor: make a new one, edit, play with bots, copy or delete.
struct MapEditorView: View {
    @Environment(AppRouter.self) private var router
    @State private var newName = ""
    @State private var deleting: CustomMap?
    @State private var importing = false
    @State private var importFailed = false
    private var store: CustomMapStore { CustomMapStore.shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("editor.intro")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    TextField(store.nextName(), text: $newName)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: newName) { _, new in if new.count > 24 { newName = String(new.prefix(24)) } }
                    Button {
                        AudioEngine.shared.play(.uiClick)
                        let name = newName.trimmingCharacters(in: .whitespaces)
                        let map = store.create(name: name.isEmpty ? store.nextName() : name)
                        newName = ""
                        router.start(GameConfig(mode: .freeTraining, map: .pixelArena, customMap: map.id, editing: true))
                    } label: {
                        Label("editor.new", systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(VoxelButtonStyle(kind: .primary, compact: true))
                    .frame(maxWidth: 170)
                }
                Button {
                    importing = true
                } label: {
                    Label("editor.import", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                }
                .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
                if importFailed {
                    Text("editor.importFailed").font(.caption).foregroundStyle(Palette.danger)
                }
                if store.maps.isEmpty {
                    Text("editor.empty").font(.callout).foregroundStyle(.secondary).padding(.vertical, 8)
                }
                ForEach(store.maps) { map in row(map) }
            }
        }
        .scrollIndicators(.hidden)
        .onAppear { store.reload() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            importFailed = (try? Data(contentsOf: url)).flatMap { store.importMap(from: $0) } == nil
        }
        .confirmationDialog("editor.delete.confirm", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("editor.delete", role: .destructive) {
                if let deleting { store.delete(deleting) }
                deleting = nil
            }
        } message: {
            Text(verbatim: deleting?.name ?? "")
        }
    }

    private func row(_ map: CustomMap) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: map.name).font(.system(.headline, design: .rounded, weight: .bold))
                    Text(String(format: L10n.string("editor.summary"), map.spawnsT.count, map.spawnsCT.count, map.hasSites ? 2 : 0)
                         + " · " + map.edited.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("editor.sky", selection: Binding(get: { map.sky }, set: { sky in var m = map; m.sky = sky; store.save(m) })) {
                    ForEach(CustomSky.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                }
                .labelsHidden()
                .frame(maxWidth: 130)
            }
            HStack(spacing: 6) {
                Button {
                    AudioEngine.shared.play(.uiClick)
                    router.start(GameConfig(mode: .freeTraining, map: .pixelArena, customMap: map.id, editing: true))
                } label: { Label("editor.edit", systemImage: "hammer.fill").frame(maxWidth: .infinity) }
                Menu {
                    ForEach(playableModes(map)) { mode in
                        Button(mode.titleKey) {
                            router.start(GameConfig(mode: mode, map: .pixelArena, botsPerTeam: 3, difficulty: AppSettings.shared.botDifficulty, customMap: map.id))
                        }
                    }
                } label: { Label("editor.play", systemImage: "play.fill").frame(maxWidth: .infinity) }
                if let file = store.shareFile(for: map) {
                    ShareLink(item: file) { Image(systemName: "square.and.arrow.up") }
                        .accessibilityLabel(Text("editor.share"))
                }
                Button {
                    store.duplicate(map)
                } label: { Image(systemName: "plus.square.on.square") }
                .accessibilityLabel(Text("editor.duplicate"))
                Button {
                    deleting = map
                } label: { Image(systemName: "trash") }
                .accessibilityLabel(Text("editor.delete"))
            }
            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
        }
        .padding(10)
        .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 4))
    }

    /// Bomb defusal needs both sites; the other modes play on any map.
    private func playableModes(_ map: CustomMap) -> [GameMode] {
        var modes: [GameMode] = [.teamDeathmatch, .freeForAll, .kingOfTheHill, .armsRace, .freeTraining]
        if map.hasSites { modes.insert(contentsOf: [.bombDefusal, .wingman], at: 0) }
        return modes
    }
}
