//
//  NotesView.swift
//  boringNotch
//

import Carbon.HIToolbox
import Defaults
import SwiftUI

/// Grid of up to `maxNoteCards` cards; each card is a rich-text note or a to-do list (toggled per card).
/// Cards keep one size: 2 columns up to 4 cards, 3 from 5; the notch grows to fit (`BoringViewModel.openSize`).
struct NotesView: View {
    @EnvironmentObject private var vm: BoringViewModel
    @Default(.noteCards) private var cards

    /// Changes the cards and the notch size in one animation, so rows never squeeze or slide while it resizes.
    private func changeCards(_ change: (inout [NoteCard]) -> Void) {
        withAnimation(.smooth) {
            change(&cards)
            vm.refreshOpenSize()
        }
    }

    var body: some View {
        let columns = cards.count > 4 ? 3 : 2
        HStack(spacing: 8) {
            VStack(spacing: 8) {
                ForEach(Array(stride(from: 0, to: cards.count, by: columns)), id: \.self) { start in
                    HStack(spacing: 8) {
                        ForEach(start..<start + columns, id: \.self) { index in
                            if index < cards.count {
                                cardView(index)
                            } else {
                                Color.clear.frame(width: notesCardWidth, height: notesRowHeight)
                            }
                        }
                    }
                }
            }

            // Gone at the max; the notch narrows by its column (`openSize`), so cards keep their size.
            if cards.count < maxNoteCards {
                Button {
                    changeCards { $0.append(NoteCard()) }
                } label: {
                    Image(systemName: "plus")
                        .frame(maxHeight: .infinity)
                        .frame(width: 28)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.08)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.gray)
                .transition(.opacity)
            }
        }
        .padding(.top, 4)
    }

    /// Looks the card up by id: the editor can read its binding after a removal, before ForEach rebuilds.
    private func binding(_ id: UUID) -> Binding<NoteCard> {
        Binding(
            get: { cards.first { $0.id == id } ?? NoteCard(id: id) },
            set: { card in
                if let i = cards.firstIndex(where: { $0.id == id }) { cards[i] = card }
            }
        )
    }

    private func cardView(_ index: Int) -> some View {
        let id = cards[index].id
        let card = binding(id)
        return Group {
            if card.wrappedValue.isTodo {
                TodoListView(todos: card.todos)
            } else {
                RichNoteEditor(rtf: card.rtf)
                    .padding(6)
                    .overlay(alignment: .topLeading) {
                        if card.wrappedValue.rtf.isEmpty {
                            Text("Note \(index + 1)")
                                .font(.system(size: 12))
                                .foregroundStyle(.gray)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .allowsHitTesting(false)
                        }
                    }
            }
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 4) {
                // The other kind's content is kept, so switching back restores it.
                Button {
                    withAnimation(.smooth) { card.wrappedValue.isTodo.toggle() }
                } label: {
                    Image(systemName: card.wrappedValue.isTodo ? "note.text" : "checklist")
                }
                .help(card.wrappedValue.isTodo ? "Use as note" : "Use as to-do list")
                if cards.count > 1 {
                    Button {
                        changeCards { $0.removeAll { $0.id == id } }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.gray)
            .padding(4)
        }
        .frame(width: notesCardWidth, height: notesRowHeight)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.08)))
    }
}

/// One card of the notes grid. Both the note text and the to-do items are stored, so switching kinds
/// never loses either.
struct NoteCard: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id = UUID()
    var isTodo = false
    var rtf = Data()
    var todos: [TodoItem] = []

    /// First launch after the update: build `noteCards` from the old `notesRTF` (card 0 was the to-do
    /// list, its RTF slot kept) and `todos` keys. The old keys stay untouched.
    static func migrateIfNeeded() {
        // Not `suite.object(forKey:) == nil`: Defaults registers the [] default, so that is never nil.
        // The grid never lets the last card go, so empty means not migrated yet.
        guard Defaults[.noteCards].isEmpty else { return }
        var cards = Defaults[.notes].enumerated().map { index, rtf in NoteCard(isTodo: index == 0, rtf: rtf) }
        if cards.isEmpty { cards = [NoteCard(isTodo: true)] }
        cards[0].todos = Defaults[.todos]
        Defaults[.noteCards] = cards
    }
}

struct TodoItem: Codable, Hashable, Identifiable, Defaults.Serializable {
    var id = UUID()
    var title = ""
    var done = false
}

/// [ ] toggles done (dimmed + struck through); done items get a trash button to remove them one by one.
private struct TodoListView: View {
    @Binding var todos: [TodoItem]
    @FocusState private var focused: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Title sits where a note's first line does (11pt in, 6pt down); the + is an overlay so it
            // doesn't make the row taller and push the title down.
            Text("To-do")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.gray)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    Button(action: add) {
                        Image(systemName: "plus")
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.gray)
                }
                .padding(.trailing, 40) // room for the card's kind/delete buttons

            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach($todos) { $item in
                        row($item)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
        }
        .padding(.horizontal, 11)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private func row(_ item: Binding<TodoItem>) -> some View {
        let done = item.wrappedValue.done
        return HStack(spacing: 6) {
            Button {
                withAnimation(.smooth) { item.wrappedValue.done.toggle() }
            } label: {
                Image(systemName: done ? "checkmark.square.fill" : "square")
            }
            .buttonStyle(.plain)

            if done {
                Text(item.wrappedValue.title)
                    .strikethrough()
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    withAnimation(.smooth) { todos.removeAll { $0.id == item.wrappedValue.id } }
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.gray)
            } else {
                TextField("New item", text: item.title)
                    .textFieldStyle(.plain)
                    .focused($focused, equals: item.wrappedValue.id)
                    .onSubmit {
                        // Enter starts the next item right below; on an empty item it does nothing.
                        guard !item.wrappedValue.title.isEmpty else { return }
                        add(after: item.wrappedValue.id)
                    }
            }
        }
        .font(.system(size: 12))
        .opacity(done ? 0.45 : 1)
    }

    private func add() { add(after: nil) }

    private func add(after id: UUID?) {
        let item = TodoItem()
        let index = id.flatMap { id in todos.firstIndex { $0.id == id } }.map { $0 + 1 } ?? todos.count
        withAnimation(.smooth) { todos.insert(item, at: index) }
        // The notch panel only turns key when a text view is clicked; make it key so typing lands in the new row.
        NSApp.windows.first { $0 is BoringNotchSkyLightWindow && $0.frame.contains(NSEvent.mouseLocation) }?.makeKey()
        DispatchQueue.main.async { focused = item.id }
    }
}

/// NSTextView-backed note editor: SwiftUI's TextEditor has no rich text before macOS 26.
/// ⌘B toggles bold, ⌘U toggles underline. Content is stored as RTF.
private struct RichNoteEditor: NSViewRepresentable {
    @Binding var rtf: Data

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = NoteTextView(frame: .zero)
        textView.isRichText = true
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.font = .systemFont(ofSize: 12)
        textView.textColor = .white
        textView.insertionPointColor = .white
        textView.textContainerInset = .zero
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = context.coordinator
        textView.textStorage?.delegate = context.coordinator

        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        // Reload only on outside changes (e.g. a note was removed and indices shifted), not our own edits.
        guard rtf != context.coordinator.lastRTF,
              let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.lastRTF = rtf
        textView.textStorage?.setAttributedString(NSAttributedString(rtf: rtf, documentAttributes: nil) ?? NSAttributedString())
        if rtf.isEmpty {
            // Empty storage carries no attributes; keep new text white 12pt on the dark notch.
            textView.typingAttributes = [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.white]
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {
        var parent: RichNoteEditor
        var lastRTF: Data?

        init(_ parent: RichNoteEditor) { self.parent = parent }

        /// Pasted rich text brings its own colors (often black, invisible on the dark card), highlights and
        /// sizes: force white 12pt text, drop backgrounds. Bold/underline and the font family stay.
        /// Also fixes old notes on load.
        func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                         range editedRange: NSRange, changeInLength delta: Int) {
            guard editedMask.contains(.editedCharacters), editedRange.length > 0 else { return }
            textStorage.addAttribute(.foregroundColor, value: NSColor.white, range: editedRange)
            textStorage.removeAttribute(.backgroundColor, range: editedRange)
            textStorage.enumerateAttribute(.font, in: editedRange) { value, range, _ in
                let font = value as? NSFont ?? .systemFont(ofSize: 12)
                if font.pointSize != 12 {
                    textStorage.addAttribute(.font, value: NSFontManager.shared.convert(font, toSize: 12), range: range)
                }
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let storage = (notification.object as? NSTextView)?.textStorage else { return }
            let range = NSRange(location: 0, length: storage.length)
            let data = storage.length == 0 ? Data() :
                (try? storage.data(from: range, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])) ?? Data()
            lastRTF = data
            parent.rtf = data
        }
    }
}

/// The notch app has no menu bar, so ⌘B / ⌘U are handled here instead of the Format menu.
private final class NoteTextView: NSTextView {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        // Non-Latin input (e.g. 2-Set Korean) sends ⌘B as "ㅠ" and ⌘U as "ㅕ", so fall back to the key
        // position there. ASCII layouts (incl. Dvorak) keep matching by character.
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
        let isASCII = chars.unicodeScalars.allSatisfy(\.isASCII)
        func matches(_ char: String, _ keyCode: Int) -> Bool {
            isASCII ? chars == char : Int(event.keyCode) == keyCode
        }
        if matches("b", kVK_ANSI_B) { toggleBold(); return true }
        if matches("u", kVK_ANSI_U) { underline(nil); return true }
        return super.performKeyEquivalent(with: event)
    }

    private func toggleBold() {
        let fontManager = NSFontManager.shared
        func toggled(_ font: NSFont, makeBold: Bool) -> NSFont {
            makeBold ? fontManager.convert(font, toHaveTrait: .boldFontMask)
                     : fontManager.convert(font, toNotHaveTrait: .boldFontMask)
        }
        let isBold = { (font: NSFont) in fontManager.traits(of: font).contains(.boldFontMask) }
        let fallback = NSFont.systemFont(ofSize: 12)

        let range = selectedRange()
        if range.length == 0 {
            let font = typingAttributes[.font] as? NSFont ?? fallback
            typingAttributes[.font] = toggled(font, makeBold: !isBold(font))
            return
        }

        guard let storage = textStorage, shouldChangeText(in: range, replacementString: nil) else { return }
        var allBold = true
        storage.enumerateAttribute(.font, in: range) { value, _, _ in
            if !isBold(value as? NSFont ?? fallback) { allBold = false }
        }
        storage.beginEditing()
        storage.enumerateAttribute(.font, in: range) { value, subrange, _ in
            storage.addAttribute(.font, value: toggled(value as? NSFont ?? fallback, makeBold: !allBold), range: subrange)
        }
        storage.endEditing()
        didChangeText()
    }
}

#Preview {
    NotesView()
        .environmentObject(BoringViewModel())
        .frame(width: 600, height: 140)
        .padding()
        .background(.black)
        .preferredColorScheme(.dark)
}
