//
//  generic.swift
//  boringNotch
//
//  Created by Harsh Vardhan  Goswami  on 04/08/24.
//

import Foundation
import Defaults

public enum Style {
    case notch
    case floating
}

public enum ContentType: Int, Codable, Hashable, Equatable {
    case normal
    case menu
    case settings
}

public enum NotchState {
    case closed
    case open
}

public enum NotchViews: String, Defaults.Serializable {
    case home
    case shelf
    case notes
    case system
    case awake
}

/// Cards of the System tab, in display order. The ones shown are `Defaults[.systemCards]`.
enum SystemCard: String, CaseIterable, Defaults.Serializable {
    case thermal, cpu, memory, storage, battery, network, claude
    case diskIO, bluetooth, ports, clocks, markets, screenTime

    var title: String {
        switch self {
        case .thermal: "Temp"
        case .cpu: "CPU"
        case .memory: "Memory"
        case .storage: "Storage"
        case .battery: "Battery"
        case .network: "Network"
        case .claude: "Claude"
        case .diskIO: "Disk I/O"
        case .bluetooth: "Bluetooth"
        case .ports: "Ports"
        case .clocks: "World clock"
        case .markets: "Markets"
        case .screenTime: "Screen time"
        }
    }

    var icon: String {
        switch self {
        case .thermal: "thermometer.medium"
        case .cpu: "cpu"
        case .memory: "memorychip"
        case .storage: "internaldrive"
        case .battery: "battery.75percent"
        case .network: "network"
        case .claude: "sparkle"
        case .diskIO: "speedometer"
        case .bluetooth: "headphones"
        case .ports: "server.rack"
        case .clocks: "clock"
        case .markets: "chart.line.uptrend.xyaxis"
        case .screenTime: "hourglass"
        }
    }
}

enum SettingsEnum {
    case general
    case about
    case charge
    case download
    case mediaPlayback
    case hud
    case shelf
    case extensions
}

enum DownloadIndicatorStyle: String, Defaults.Serializable {
    case progress = "Progress"
    case percentage = "Percentage"
}

enum DownloadIconStyle: String, Defaults.Serializable {
    case onlyAppIcon = "Only app icon"
    case onlyIcon = "Only download icon"
    case iconAndAppIcon = "Icon and app icon"
}

enum MirrorShapeEnum: String, Defaults.Serializable {
    case rectangle = "Rectangular"
    case circle = "Circular"
}

enum WindowHeightMode: String, Defaults.Serializable {
    case matchMenuBar = "Match menubar height"
    case matchRealNotchSize = "Match real notch height"
    case custom = "Custom height"
}

enum SliderColorEnum: String, CaseIterable, Defaults.Serializable {
    case white = "White"
    case albumArt = "Match album art"
    case accent = "Accent color"
}
