//
//  sizeMatters.swift
//  boringNotch
//
//  Created by Harsh Vardhan  Goswami  on 05/08/24.
//

import Defaults
import Foundation
import SwiftUI

let downloadSneakSize: CGSize = .init(width: 65, height: 1)
let batterySneakSize: CGSize = .init(width: 160, height: 1)

let shadowPadding: CGFloat = 20
let openNotchSize: CGSize = .init(width: 640, height: 190)
// Notes tab: rows are ~as tall as a note is wide (~290-300pt), so each note is near-square.
let notesRowHeight: CGFloat = 295
let maxNoteCards = 9
// Notes cards have a fixed size (the 2x2 size in a 640pt notch: 640 - 2*31 insets - 36 for the + button
// - 8 gap, halved) so adding/removing a row never squeezes or stretches the others; the notch grows to fit:
// 2 columns up to 4 cards, 3 from 5, rows after that (3x3 at most).
let notesCardWidth: CGFloat = (openNotchSize.width - 2 * 31 - 36 - 8) / 2

/// Open notes notch width for `columns` cards plus the + button, inside the open-notch side insets.
/// `addButton`: the 28pt add column (+ 8 spacing) right of the cards; gone once `maxNoteCards` is reached.
func notesNotchWidth(columns: Int, inset: CGFloat, addButton: Bool = true) -> CGFloat {
    2 * inset + CGFloat(columns) * notesCardWidth + CGFloat(columns - 1) * 8 + (addButton ? 8 + 28 : 0)
}

/// Horizontal inset of open-notch content (ContentView's corner padding + 12).
@MainActor func openNotchHorizontalInset() -> CGFloat {
    (Defaults[.cornerRadiusScaling] ? cornerRadiusInsets.opened.top : cornerRadiusInsets.opened.bottom) + 12
}
// Open-notch height outside the notes grid (header + paddings): 190pt notch held a 136pt row.
let notesChromeHeight: CGFloat = openNotchSize.height - 136
// System tab: 3 cards per row, ~150pt per row, at most maxSystemCards cards.
let maxSystemCards = 9
func systemNotchHeight(cards: Int) -> CGFloat {
    let rows = CGFloat(max(1, (min(cards, maxSystemCards) + 2) / 3))
    return notesChromeHeight + 150 * rows + 6 * (rows - 1)
}
// Awake tab: mode row 44 + timer row 26 + status line ~13 + spacing/top padding 16.
let awakeNotchHeight: CGFloat = notesChromeHeight + 100
// Window room for a 3x3 notes grid under a header up to 50pt (notched displays are ~32-38pt).
let notesMaxNotchHeight: CGFloat = 50 + 24 + notesRowHeight * 3 + 8 * 2
let windowSize: CGSize = .init(width: notesNotchWidth(columns: 3, inset: cornerRadiusInsets.opened.bottom + 12), height: max(openNotchSize.height, notesMaxNotchHeight, systemNotchHeight(cards: maxSystemCards)) + shadowPadding)
let cornerRadiusInsets: (opened: (top: CGFloat, bottom: CGFloat), closed: (top: CGFloat, bottom: CGFloat)) = (opened: (top: 19, bottom: 24), closed: (top: 6, bottom: 14))

enum MusicPlayerImageSizes {
    static let cornerRadiusInset: (opened: CGFloat, closed: CGFloat) = (opened: 13.0, closed: 4.0)
    static let size = (opened: CGSize(width: 90, height: 90), closed: CGSize(width: 20, height: 20))
}

@MainActor func getScreenFrame(_ screenUUID: String? = nil) -> CGRect? {
    var selectedScreen = NSScreen.main

    if let uuid = screenUUID {
        selectedScreen = NSScreen.screen(withUUID: uuid)
    }
    
    if let screen = selectedScreen {
        return screen.frame
    }
    
    return nil
}

@MainActor func getClosedNotchSize(screenUUID: String? = nil) -> CGSize {
    // Default notch size, to avoid using optionals
    var notchHeight: CGFloat = Defaults[.nonNotchHeight]
    var notchWidth: CGFloat = 185

    var selectedScreen = NSScreen.main

    if let uuid = screenUUID {
        selectedScreen = NSScreen.screen(withUUID: uuid)
    }

    // Check if the screen is available
    if let screen = selectedScreen {
        // Calculate and set the exact width of the notch
        if let topLeftNotchpadding: CGFloat = screen.auxiliaryTopLeftArea?.width,
           let topRightNotchpadding: CGFloat = screen.auxiliaryTopRightArea?.width
        {
            notchWidth = screen.frame.width - topLeftNotchpadding - topRightNotchpadding + 4
        }

        // Check if the Mac has a notch
        if screen.safeAreaInsets.top > 0 {
            // This is a display WITH a notch - use notch height settings
            notchHeight = Defaults[.notchHeight]
            if Defaults[.notchHeightMode] == .matchRealNotchSize {
                notchHeight = screen.safeAreaInsets.top
            } else if Defaults[.notchHeightMode] == .matchMenuBar {
                notchHeight = screen.frame.maxY - screen.visibleFrame.maxY
            }
        } else {
            // This is a display WITHOUT a notch - use non-notch height settings
            notchHeight = Defaults[.nonNotchHeight]
            if Defaults[.nonNotchHeightMode] == .matchMenuBar {
                notchHeight = screen.frame.maxY - screen.visibleFrame.maxY
            }
        }
    }

    return .init(width: notchWidth, height: notchHeight)
}
