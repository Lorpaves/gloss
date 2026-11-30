//
//  KeyboardSelectionTracker.swift
//  Gloss
//
//  Created by Lorpaves on 2026/11/16.
//

import Foundation

/// Tells when a selection made with the keyboard is ready to be read.
///
/// ⌘A selects everything at once. Shift with the arrow keys selects step by step, and a held key repeats, so that
/// selection is only read once Shift is let go, the way a drag is read when the button comes up.
///
/// An editor's vim mode selects with plain keys: `v`, `V` or ⌃V, then motions such as `w` or `j`. Nothing about a
/// key tells a motion from typing, so after one of those three every key asks for the selection to be read again.
/// That stops once a few reads in a row have found nothing selected (``visualSelectionWasRead(found:)``): one
/// isn't enough, because an editor may report nothing for `v` itself until a motion follows. Typing a word with a
/// "v" in it costs those few reads.
internal struct KeyboardSelectionTracker: Sendable {
    // MARK: - Properties

    /// Shift is down and has extended the selection.
    private var isExtending = false
    /// `v`, `V` or ⌃V was pressed, and the reads since haven't shown the keys to be typing.
    private var isVisual = false
    /// Reads in a row, each after its own run of keys, that found nothing selected.
    private var emptyVisualReads = 0

    /// How many such reads it takes to call the keys typing.
    private static let emptyReadsThatEndVisual = 3

    // MARK: - Actions

    /// Takes a key press.
    /// - Parameters:
    ///   - keyCode: The key's virtual key code.
    ///   - characters: What the key types in the current keyboard layout, modifiers aside.
    ///   - modifiers: Modifier keys held.
    ///   - isRepeat: Whether the press comes from holding the key.
    /// - Returns: The selection to read now, if this press completed one.
    internal mutating func keyDown(
        keyCode: UInt16,
        characters: String?,
        modifiers: PointerModifiers,
        isRepeat: Bool
    ) -> SelectionKey? {
        switch SelectionKey.classify(keyCode: keyCode, characters: characters, modifiers: modifiers) {
        case .selectAll:
            isExtending = false
            return isRepeat ? nil : .selectAll
        case .extend:
            isExtending = true
            return nil
        case .visual:
            isExtending = false
            isVisual = true
            emptyVisualReads = 0
            return .visual
        case nil:
            // Typing replaces what Shift selected.
            isExtending = false
            // With ⌘ it is a shortcut (copying, say), which leaves a visual selection as it is.
            return isVisual && !modifiers.contains(.command) ? .visual : nil
        }
    }

    /// Takes what a read asked for by ``SelectionKey/visual`` came to.
    /// - Parameter found: Whether anything was selected.
    internal mutating func visualSelectionWasRead(found: Bool) {
        guard isVisual else { return }
        guard !found else {
            emptyVisualReads = 0
            return
        }
        emptyVisualReads += 1
        if emptyVisualReads >= Self.emptyReadsThatEndVisual {
            isVisual = false
        }
    }

    /// Takes the news that a visual selection is over, as after a click: the keys that follow are typing again.
    internal mutating func visualSelectionEnded() {
        isVisual = false
        emptyVisualReads = 0
    }

    /// Takes a change of the modifier keys held.
    /// - Returns: The selection to read now, if letting Shift go completed one.
    internal mutating func modifiersChanged(to modifiers: PointerModifiers) -> SelectionKey? {
        guard isExtending, !modifiers.contains(.shift) else { return nil }
        isExtending = false
        return .extend
    }
}
