//
//  GeneralSettings.swift
//  boringNotch
//

import Defaults
import KeyboardShortcuts
import LaunchAtLogin
import SwiftUI

/// Everyday setup: the app itself, displays, how the notch opens and closes, tabs, shortcuts.
/// Rarely touched options sit in the collapsed "More" group.
struct GeneralSettings: View {
    @State private var screens: [(uuid: String, name: String)] = NSScreen.screens.compactMap { screen in
        guard let uuid = screen.displayUUID else { return nil }
        return (uuid, screen.localizedName)
    }
    @ObservedObject var coordinator = BoringViewCoordinator.shared

    @Default(.gestureSensitivity) var gestureSensitivity
    @Default(.minimumHoverDuration) var minimumHoverDuration
    @Default(.showOnAllDisplays) var showOnAllDisplays
    @Default(.automaticallySwitchDisplay) var automaticallySwitchDisplay
    @Default(.enableGestures) var enableGestures
    @Default(.openNotchOnHover) var openNotchOnHover
    @Default(.tabOrder) var tabOrder

    private func moveTab(at index: Int, by offset: Int) {
        var order = completeTabOrder(tabOrder)
        order.swapAt(index, index + offset)
        tabOrder = order
    }

    @Default(.hiddenTabs) var hiddenTabs

    private func isShown(_ view: NotchViews) -> Binding<Bool> {
        Binding(
            get: { !hiddenTabs.contains(view) },
            set: { show in
                hiddenTabs.removeAll { $0 == view }
                guard !show else { return }
                hiddenTabs.append(view)
                if coordinator.currentView == view { coordinator.currentView = .home }
            }
        )
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { Defaults[.menubarIcon] },
                    set: { Defaults[.menubarIcon] = $0 }
                )) {
                    Text("Show menu bar icon")
                }
                .tint(.effectiveAccent)
                LaunchAtLogin.Toggle("Launch at login")
                Defaults.Toggle(key: .settingsIconInNotch) {
                    Text("Show settings icon in notch")
                }
            } header: {
                Text("App")
            }

            Section {
                Defaults.Toggle(key: .showOnAllDisplays) {
                    Text("Show on all displays")
                }
                .onChange(of: showOnAllDisplays) {
                    NotificationCenter.default.post(
                        name: Notification.Name.showOnAllDisplaysChanged, object: nil)
                }
                Picker("Preferred display", selection: $coordinator.preferredScreenUUID) {
                    ForEach(screens, id: \.uuid) { screen in
                        Text(screen.name).tag(screen.uuid as String?)
                    }
                }
                .onChange(of: NSScreen.screens) {
                    screens = NSScreen.screens.compactMap { screen in
                        guard let uuid = screen.displayUUID else { return nil }
                        return (uuid, screen.localizedName)
                    }
                }
                .disabled(showOnAllDisplays)
                
                Defaults.Toggle(key: .automaticallySwitchDisplay) {
                    Text("Automatically switch displays")
                }
                    .onChange(of: automaticallySwitchDisplay) {
                        NotificationCenter.default.post(
                            name: Notification.Name.automaticallySwitchDisplayChanged, object: nil)
                    }
                    .disabled(showOnAllDisplays)
            } header: {
                Text("Displays")
            }


            Section {
                Defaults.Toggle(key: .openNotchOnHover) {
                    Text("Open notch on hover")
                }
                Defaults.Toggle(key: .keepNotchOpenOnHoverExit) {
                    Text("Keep notch open when mouse leaves")
                    Text("Click outside the notch to close it")
                }
                Defaults.Toggle(key: .enableHaptics) {
                        Text("Enable haptic feedback")
                }
                Toggle("Remember last tab", isOn: $coordinator.openLastTabByDefault)
                if openNotchOnHover {
                    Slider(value: $minimumHoverDuration, in: 0...1, step: 0.1) {
                        HStack {
                            Text("Hover delay")
                            Spacer()
                            Text("\(minimumHoverDuration, specifier: "%.1f")s")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: minimumHoverDuration) {
                        NotificationCenter.default.post(
                            name: Notification.Name.notchHeightChanged, object: nil)
                    }
                }
                Defaults.Toggle(key: .extendHoverArea) {
                    Text("Extend hover area")
                }
            } header: {
                Text("Open & close")
            }

            Section {
                let order = completeTabOrder(tabOrder)
                let visible = visibleTabOrder(tabOrder, hidden: hiddenTabs)
                let leadingCount = leadingTabCount(closedNotchWidth: getClosedNotchSize(screenUUID: coordinator.selectedScreenUUID).width)
                ForEach(Array(order.enumerated()), id: \.element) { index, view in
                    if let tab = allTabs.first(where: { $0.view == view }) {
                        HStack {
                            // Home is where the notch falls back to, so it can't be turned off.
                            Toggle("", isOn: isShown(view))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                                .disabled(view == .home)
                            Image(systemName: tab.icon)
                                .frame(width: 20)
                            Text(tab.label)
                            Spacer()
                            if let position = visible.firstIndex(of: view) {
                                Text(position < leadingCount ? "Left of notch" : "Right of notch")
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Hidden")
                                    .foregroundStyle(.secondary)
                            }
                            Button {
                                moveTab(at: index, by: -1)
                            } label: {
                                Image(systemName: "chevron.up")
                            }
                            .disabled(index == 0)
                            Button {
                                moveTab(at: index, by: 1)
                            } label: {
                                Image(systemName: "chevron.down")
                            }
                            .disabled(index == order.count - 1)
                        }
                    }
                }
            } header: {
                Text("Tabs")
            } footer: {
                Text("Switch a tab off to hide it (Home always stays). As many shown tabs as fit beside this display's notch sit left of it, the rest on the right.")
            }

            Section {
                KeyboardShortcuts.Recorder("Toggle notch open:", name: .toggleNotchOpen)
                KeyboardShortcuts.Recorder("Toggle sneak peek:", name: .toggleSneakPeek)
            } header: {
                Text("Shortcuts")
            } footer: {
                Text("Sneak peek shows the media title and artist under the notch for a few seconds.")
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            Section {
                DisclosureGroup {
                    Defaults.Toggle(key: .enableGestures) {
                        Text("Enable gestures")
                    }
                    .disabled(!openNotchOnHover)
                    if enableGestures {
                        Defaults.Toggle(key: .closeGestureEnabled) {
                            Text("Close gesture")
                        }
                        Slider(value: $gestureSensitivity, in: 100...300, step: 100) {
                            HStack {
                                Text("Gesture sensitivity")
                                Spacer()
                                Text(
                                    Defaults[.gestureSensitivity] == 100
                                        ? "High" : Defaults[.gestureSensitivity] == 200 ? "Medium" : "Low"
                                )
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Text("Two-finger swipe up on notch to close, two-finger swipe down on notch to open when **Open notch on hover** is off.")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                } label: {
                    HStack {
                        Text("Gestures")
                        customBadge(text: "Beta")
                    }
                }
                DisclosureGroup("Window behavior") {
                    Defaults.Toggle(key: .showOnLockScreen) {
                        Text("Show notch on lock screen")
                    }
                    Defaults.Toggle(key: .hideFromScreenRecording) {
                        Text("Hide from screen recording")
                    }
                }
            } header: {
                Text("More")
            }
        }
        .toolbar {
            Button("Quit app") {
                NSApp.terminate(self)
            }
            .controlSize(.extraLarge)
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("General")
        .onChange(of: openNotchOnHover) {
            if !openNotchOnHover {
                enableGestures = true
            }
        }
    }
}
