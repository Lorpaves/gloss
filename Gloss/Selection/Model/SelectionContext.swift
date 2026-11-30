//
//  SelectionContext.swift
//  Gloss
//
//  Created by Lorpaves on 2026/11/30.
//

import Foundation

/// A few whole lines of a document around a selection, as its app reports them.
///
/// A word or two taken out of a line don't tell whether they are prose or code; the lines they sit in do (see
/// ``CodeDetector``).
internal struct SelectionContext: Equatable, Sendable {
    /// The lines, the selection's own among them.
    internal var text: String
    /// Where the selection starts in `text`, in UTF-16 units.
    internal var selectionOffset: Int
}
