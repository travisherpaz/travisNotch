//
//  AlertsSettings.swift
//  boringNotch
//

import Defaults
import SwiftUI

/// Things that pop up around the notch: the replacement volume/brightness HUD, battery notices, media sneak peek.
struct AlertsSettings: View {
    @Default(.inlineHUD) var inlineHUD
    @Default(.enableGradient) var enableGradient
    @Default(.optionKeyAction) var optionKeyAction
    @Default(.hudReplacement) var hudReplacement
    @Default(.enableSneakPeek) private var enableSneakPeek
    @Default(.sneakPeekStyles) var sneakPeekStyles
    @Default(.batteryAlertStep) var batteryAlertStep
    @State private var accessibilityAuthorized = false

    var body: some View {
        Form {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Replace system HUD")
                            .font(.headline)
                        Text("Replaces the standard macOS volume, display brightness, and keyboard brightness HUDs with a custom design.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 40)
                    Defaults.Toggle("", key: .hudReplacement)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.large)
                    .disabled(!accessibilityAuthorized)
                }
                
                if !accessibilityAuthorized {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Accessibility access is required to replace the system HUD.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            Button("Request Accessibility") {
                                XPCHelperClient.shared.requestAccessibilityAuthorization()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(.top, 6)
                }
            }

            Section {
                Picker("Option key behaviour", selection: $optionKeyAction) {
                    ForEach(OptionKeyAction.allCases) { opt in
                        Text(opt.rawValue).tag(opt)
                    }
                }
                
                Picker("Progress bar style", selection: $enableGradient) {
                    Text("Hierarchical")
                        .tag(false)
                    Text("Gradient")
                        .tag(true)
                }
                Defaults.Toggle(key: .systemEventIndicatorShadow) {
                    Text("Enable glowing effect")
                }
                Defaults.Toggle(key: .systemEventIndicatorUseAccent) {
                    Text("Tint progress bar with accent color")
                }
            } header: {
                Text("HUD options")
            }
            .disabled(!hudReplacement)

            Section {
                Defaults.Toggle(key: .showOpenNotchHUD) {
                    Text("Show HUD in open notch")
                }
                Defaults.Toggle(key: .showOpenNotchHUDPercentage) {
                    Text("Show percentage")
                }
                .disabled(!Defaults[.showOpenNotchHUD])
            } header: {
                HStack {
                    Text("HUD in open notch")
                    customBadge(text: "Beta")
                }
            }
            .disabled(!hudReplacement)

            Section {
                Picker("HUD style", selection: $inlineHUD) {
                    Text("Default")
                        .tag(false)
                    Text("Inline")
                        .tag(true)
                }
                .onChange(of: Defaults[.inlineHUD]) {
                    if Defaults[.inlineHUD] {
                        withAnimation {
                            Defaults[.systemEventIndicatorShadow] = false
                            Defaults[.enableGradient] = false
                        }
                    }
                }
                
                Defaults.Toggle(key: .showClosedNotchHUDPercentage) {
                    Text("Show percentage")
                }
            } header: {
                Text("HUD in closed notch")
            }
            .disabled(!Defaults[.hudReplacement])

            Section {
                Defaults.Toggle(key: .showPowerStatusNotifications) {
                    Text("Show power status notifications")
                }
                Defaults.Toggle(key: .showBatteryPercentage) {
                    Text("Show battery percentage")
                }
            } header: {
                Text("Battery")
            }

            Section {
                Defaults.Toggle(key: .chargingStepAlerts) {
                    Text("While charging")
                }
                Defaults.Toggle(key: .dischargingStepAlerts) {
                    Text("While on battery")
                }
                Picker("Every", selection: $batteryAlertStep) {
                    ForEach([5, 10, 20], id: \.self) { step in
                        Text("\(step)%").tag(step)
                    }
                }
            } header: {
                Text("Battery level")
            } footer: {
                Text("A notice by the notch each time the level crosses a step, like 10% → 20% → 30% while charging or 90% → 80% → 70% on battery. At 20% and below on battery it turns red.")
            }

            Section {
                Defaults.Toggle(key: .temperatureAlerts) {
                    Text("CPU temperature")
                }
            } header: {
                Text("Temperature")
            } footer: {
                Text("A notice at 50°C and at every further 10°C, and once more when it is back to normal (it has to drop a couple of degrees below 50°C first, so a reading hovering at the edge doesn't repeat). Uses the same CPU reading as the System tab.")
            }

            Section {
                Toggle("Show sneak peek on playback changes", isOn: $enableSneakPeek)
                Picker("Sneak peek style", selection: $sneakPeekStyles) {
                    ForEach(SneakPeekStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
            } header: {
                Text("Sneak peek")
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Alerts")
        .task {
            accessibilityAuthorized = await XPCHelperClient.shared.isAccessibilityAuthorized()
        }
        .onAppear {
            XPCHelperClient.shared.startMonitoringAccessibilityAuthorization()
        }
        .onDisappear {
            XPCHelperClient.shared.stopMonitoringAccessibilityAuthorization()
        }
        .onReceive(NotificationCenter.default.publisher(for: .accessibilityAuthorizationChanged)) { notification in
            if let granted = notification.userInfo?["granted"] as? Bool {
                accessibilityAuthorized = granted
            }
        }
    }
}

#Preview {
    AlertsSettings()
}
