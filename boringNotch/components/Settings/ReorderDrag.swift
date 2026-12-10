//
//  ReorderDrag.swift
//  boringNotch
//

import SwiftUI

/// Makes a row or chip both draggable and a drop target, for reordering by dragging.
/// `id` is the item's raw value; `move(dragged, target)` returns false for payloads it doesn't know
/// (text dragged in from another app).
private struct Reorderable: ViewModifier {
    let id: String
    let move: (_ dragged: String, _ target: String) -> Bool
    @State private var targeted = false

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.effectiveAccent.opacity(targeted ? 0.25 : 0)))
            .draggable(id)
            .dropDestination(for: String.self) { items, _ in
                guard let dragged = items.first else { return false }
                return move(dragged, id)
            } isTargeted: { targeted = $0 }
    }
}

extension View {
    func reorderable(_ id: String, move: @escaping (_ dragged: String, _ target: String) -> Bool) -> some View {
        modifier(Reorderable(id: id, move: move))
    }
}
