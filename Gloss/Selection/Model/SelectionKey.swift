//
//  SelectionKey.swift
//  Gloss
//
//  Created by Lorpaves on 2026/11/16.
//

import Foundation

/// A key press that selects text.
internal enum SelectionKey: Equatable, Sendable {
    /// ⌘A.
    case selectAll
    /// Shift with an arrow key, Home, End, Page Up or Page Down, alone or with ⌥ or ⌘, which extends the selection.
    case extend
    /// `v`, `V` or ⌃V, which start a visual selection in an editor's vim mode, and the keys typed after one of
    /// them, which may be the motions that extend it.
    case visual

    // MARK: - Properties

    /// How long to wait for the app to finish updating its selection before reading it.
    internal var settleDelay: Duration {
        switch self {
        case .selectAll:
            // Selecting a whole document takes some apps a moment.
            .milliseconds(200)
        case .extend:
            .milliseconds(120)
        case .visual:
            // Motions come in quick runs (`vjjj`, `v3w`), and each key puts off the read of the one before, so
            // this is how long the keys have to rest before the selection counts as made.
            .milliseconds(350)
        }
    }

    /// The fewest characters a selection of this kind has to have. `v` alone already selects the character under
    /// the cursor, before any motion has said what to select.
    internal var minimumLength: Int {
        self == .visual ? 2 : 1
    }

    /// Arrow keys, Home, End, Page Up and Page Down. Unlike letters, these sit on the same keys in every layout.
    private static let navigationKeyCodes: Set<UInt16> = [123, 124, 125, 126, 115, 119, 116, 121]

    // MARK: - Classification

    /// Decides whether a key press selects text.
    /// - Parameters:
    ///   - keyCode: The key's virtual key code.
    ///   - characters: What the key types in the current keyboard layout, modifiers aside.
    ///   - modifiers: Modifier keys held.
    /// - Returns: The kind of selection, or `nil` for every other key.
    internal static func classify(keyCode: UInt16, characters: String?, modifiers: PointerModifiers) -> SelectionKey? {
        if modifiers == .command, characters?.caseInsensitiveCompare("a") == .orderedSame {
            return .selectAll
        }
        // ⌃ with the arrow keys switches Spaces and windows.
        if modifiers.contains(.shift), !modifiers.contains(.control), navigationKeyCodes.contains(keyCode) {
            return .extend
        }
        // `v` selects by character, `V` (Shift) by line, ⌃V by block.
        if modifiers == [] || modifiers == .shift || modifiers == .control,
           characters?.caseInsensitiveCompare("v") == .orderedSame {
            return .visual
        }
        return nil
    }
}
