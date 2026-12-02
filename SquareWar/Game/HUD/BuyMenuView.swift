//
//  BuyMenuView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Buy menu: weapons by category, equipment and grenades. Number keys pick a category, then an item.
struct BuyMenuView: View {
    let session: GameSession
    @State private var category: WeaponCategory = .rifle
    @State private var showEquipment = false
    @State private var flashID: String?
    @FocusState private var focused: Bool

    private var categories: [WeaponCategory] { WeaponDatabase.buyCategories }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader(key: "buy.title")
                Spacer()
                Text(verbatim: session.hud.infiniteMoney ? "∞" : "$\(session.hud.money)")
                    .font(.system(.title3, design: .monospaced, weight: .heavy))
                    .foregroundStyle(Palette.health)
                Button {
                    session.toggleBuy()
                } label: {
                    Image(systemName: "xmark").font(.callout.weight(.bold)).frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("common.close"))
            }
            HStack(spacing: 6) {
                ForEach(Array(categories.enumerated()), id: \.element) { index, c in
                    tab(title: LocalizedStringKey(c.titleKey), number: index + 1, selected: !showEquipment && category == c) {
                        showEquipment = false
                        category = c
                    }
                }
                tab(title: "buy.equipment", number: categories.count + 1, selected: showEquipment) { showEquipment = true }
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    if showEquipment {
                        ForEach(Array(Equipment.allCases.enumerated()), id: \.element) { index, item in
                            ItemTile(number: index + 1, title: Text(LocalizedStringKey(item.titleKey)), price: item.price, flashing: flashID == item.rawValue) {
                                Image(systemName: item.symbol).font(.title).foregroundStyle(Palette.armor)
                            } action: { buy(equipment: item) }
                        }
                    } else {
                        ForEach(Array(WeaponDatabase.weapons(in: category).enumerated()), id: \.element) { index, id in
                            ItemTile(number: index + 1, title: Text(verbatim: id.spec.displayName), price: id.spec.price, flashing: flashID == id.rawValue,
                                     team: id.spec.team) {
                                WeaponIconView(id: id).frame(height: 34)
                            } action: { buy(weapon: id) }
                        }
                    }
                }
            }
            .frame(maxHeight: 300)
            Text("buy.hint")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 720)
        .glassPanel()
        .environment(\.colorScheme, .dark)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress { press in
            handleKey(press.characters)
        }
    }

    private func tab(title: LocalizedStringKey, number: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            AudioEngine.shared.play(.uiHover)
            action()
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: "\(number)").font(.system(size: 10, weight: .heavy, design: .monospaced)).opacity(0.6)
                Text(title).font(.system(.caption, design: .rounded, weight: .bold)).lineLimit(1)
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .foregroundStyle(selected ? Palette.ink : .white)
            .background(selected ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.white.opacity(0.08)), in: PixelCornerShape(step: 3))
        }
        .buttonStyle(.plain)
    }

    private func handleKey(_ characters: String) -> KeyPress.Result {
        guard let n = Int(characters), n >= 1 else { return .ignored }
        if showEquipment || categoryChosen {
            let index = n - 1
            if showEquipment {
                if Equipment.allCases.indices.contains(index) { buy(equipment: Equipment.allCases[index]) }
            } else {
                let list = WeaponDatabase.weapons(in: category)
                if list.indices.contains(index) { buy(weapon: list[index]) }
            }
            categoryChosen = false
            return .handled
        }
        if n <= categories.count {
            category = categories[n - 1]
            showEquipment = false
        } else if n == categories.count + 1 {
            showEquipment = true
        }
        categoryChosen = true
        AudioEngine.shared.play(.uiHover)
        return .handled
    }

    @State private var categoryChosen = false

    private func buy(weapon: WeaponID) {
        if session.buy(weapon) { flash(weapon.rawValue) }
    }

    private func buy(equipment: Equipment) {
        if session.buy(equipment) { flash(equipment.rawValue) }
    }

    private func flash(_ id: String) {
        withAnimation(.easeOut(duration: 0.1)) { flashID = id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { withAnimation { flashID = nil } }
    }
}

private struct ItemTile<Icon: View>: View {
    let number: Int
    let title: Text
    let price: Int
    let flashing: Bool
    var team: TeamRestriction = .both
    @ViewBuilder let icon: Icon
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(verbatim: "\(number)").font(.system(size: 10, weight: .heavy, design: .monospaced)).foregroundStyle(.secondary)
                    Spacer()
                    if team != .both {
                        Circle().fill(team == .terrorist ? Palette.terrorist : Palette.counterTerrorist).frame(width: 7, height: 7)
                    }
                }
                icon.frame(maxWidth: .infinity)
                title.font(.system(.callout, design: .rounded, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(verbatim: price == 0 ? "—" : "$\(price)").font(.system(.caption, design: .monospaced, weight: .bold)).foregroundStyle(Palette.health)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(flashing ? Palette.amber.opacity(0.35) : Color.white.opacity(hovering ? 0.12 : 0.06), in: PixelCornerShape(step: 3))
            .overlay(PixelCornerShape(step: 3).strokeBorder(hovering ? Palette.amber.opacity(0.8) : Color.white.opacity(0.08), lineWidth: 1))
            .scaleEffect(flashing ? 0.96 : (hovering ? 1.02 : 1))
            .animation(.spring(response: 0.2), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
