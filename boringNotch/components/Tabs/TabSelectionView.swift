//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import Defaults
import SwiftUI

struct TabModel: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let view: NotchViews
}

let allTabs = [
    TabModel(label: "Home", icon: "music.note", view: .home),
    TabModel(label: "Shelf", icon: "tray.fill", view: .shelf),
    TabModel(label: "Notes", icon: "note.text", view: .notes),
    TabModel(label: "System", icon: "thermometer.medium", view: .system),
    TabModel(label: "Awake", icon: "cup.and.saucer.fill", view: .awake)
]

/// Fixed so the number of tabs that fit beside the notch can be computed.
let tabButtonWidth: CGFloat = 44

/// How many tabs fit left of the hardware notch without going under it (4 with a 224pt notch);
/// the rest sit right of it, before the settings icon. Mirrors ContentView's open-notch insets.
@MainActor func leadingTabCount(closedNotchWidth: CGFloat) -> Int {
    let inset = (Defaults[.cornerRadiusScaling] ? cornerRadiusInsets.opened.top : cornerRadiusInsets.opened.bottom) + 12
    let room = (openNotchSize.width - 2 * inset - closedNotchWidth) / 2
    return max(1, Int(room / tabButtonWidth))
}

/// The saved order (Settings > Appearance > Tabs), with tabs it doesn't mention (e.g. new ones) appended.
func completeTabOrder(_ order: [NotchViews]) -> [NotchViews] {
    let known = order.filter { view in allTabs.contains { $0.view == view } }
    return known + allTabs.map(\.view).filter { !known.contains($0) }
}

/// Tabs actually shown in the notch, in order: ones turned off in Settings (or Shelf when the shelf is disabled) are dropped.
func visibleTabOrder(_ order: [NotchViews], hidden: [NotchViews]) -> [NotchViews] {
    completeTabOrder(order).filter { !hidden.contains($0) && ($0 != .shelf || Defaults[.boringShelf]) }
}

struct TabSelectionView: View {
    /// false: tabs left of the notch, true: tabs right of it.
    var trailing = false
    var leadingCount: Int
    @Default(.tabOrder) private var tabOrder
    @Default(.hiddenTabs) private var hiddenTabs
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @Namespace var animation

    private var tabs: [TabModel] {
        let visible = visibleTabOrder(tabOrder, hidden: hiddenTabs)
            .compactMap { view in allTabs.first { $0.view == view } }
        return trailing ? Array(visible.dropFirst(leadingCount)) : Array(visible.prefix(leadingCount))
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                    TabButton(label: tab.label, icon: tab.icon, selected: coordinator.currentView == tab.view) {
                        withAnimation(.smooth) {
                            coordinator.currentView = tab.view
                        }
                    }
                    .frame(height: 26)
                    .foregroundStyle(tab.view == coordinator.currentView ? .white : .gray)
                    .background {
                        if tab.view == coordinator.currentView {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                        } else {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                                .hidden()
                        }
                    }
            }
        }
        .clipShape(Capsule())
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
