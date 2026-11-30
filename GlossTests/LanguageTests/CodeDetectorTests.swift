//
//  CodeDetectorTests.swift
//  GlossTests
//
//  Created by Lorpaves on 2026/11/30.
//

import Foundation
import Testing
@testable import Gloss

struct CodeDetectorTests {
    // MARK: - Code

    @Test(arguments: [
        "let selection = try await readKeyboardSelection(key, settings: settings)",
        "guard let self, self.popup.isFollowingSelection else { return }",
        "private var isVisual = false",
        "emptyVisualReads += 1",
        "case .visual:",
        "import Foundation",
        "return nil",
        "print(\"Hello, world!\")",
        "def run(self):",
        "for item in items:",
        "public static final class Foo extends Bar implements Baz",
        "\"targetLanguage\": \"zh\",",
        "#include <stdio.h>",
        "<div class=\"popup\">Hello</div>",
        "int count;"
    ])
    func testALineOfCodeIsCode(line: String) {
        #expect(CodeDetector.isCode(line))
    }

    @Test(arguments: ["readKeyboardSelection", "empty_visual_reads", "NSWorkspace", "self.popup", "items.map()", "utf8"])
    func testANameWrittenTheWayCodeWritesItIsCode(name: String) {
        #expect(CodeDetector.isCode(name))
    }

    @Test func testAFunctionWithItsCommentIsCode() {
        let text = """
            /// Takes the news that a visual selection is over.
            internal mutating func visualSelectionEnded() {
                isVisual = false
                emptyVisualReads = 0
            }
            """
        #expect(CodeDetector.isCode(text))
    }

    @Test func testCodeThatWasCommentedOutIsStillCode() {
        #expect(CodeDetector.isCode("// let offset = logSize()"))
    }

    // MARK: - Prose

    @Test(arguments: [
        "Translation should feel instant when you select a sentence on a web page.",
        "The popup stays small for short words and grows with longer passages",
        "Nothing leaves your Mac, because the model runs entirely on the device; that is the point.",
        "Go to Settings -> Privacy -> Accessibility and enable Gloss there.",
        "Call readSelection() when the user presses a key, then wait for it to finish.",
        "For example:",
        "selection",
        "the model runs locally;",
        "Bonjour, comment allez-vous aujourd'hui ?",
        "東京(Tokyo)は日本の首都です。",
        "Use it for reading documentation (e.g. man pages) in another language."
    ])
    func testProseIsNotCode(text: String) {
        #expect(!CodeDetector.isCode(text))
    }

    @Test(arguments: ["## Install", "### 纯本地流式翻译", "## インストール", "#### Smart Language Detection"])
    func testAMarkdownHeadingIsProse(heading: String) {
        #expect(!CodeDetector.isCode(heading))
    }

    @Test(arguments: [
        "In „Datenschutz & Sicherheit“ auf „Immer erlauben“ setzen",
        "Wähle »Immer erlauben« in den ›Einstellungen‹"
    ])
    func testWordsInTheQuotationMarksOfOtherLanguagesAreProse(text: String) {
        #expect(!CodeDetector.isCode(text))
    }

    @Test(arguments: [
        "// Typing replaces what Shift selected.",
        "/// - Parameter found: Whether anything was selected.",
        "# Scrolling triggers reads right away",
        " * Reads selections of other apps through the Accessibility API.",
        "/// Takes what a read asked for by ``SelectionKey/visual`` came to."
    ])
    func testACommentIsProse(comment: String) {
        #expect(!CodeDetector.isCode(comment))
    }

    @Test func testACommentOfSeveralLinesIsProse() {
        let text = """
            /// An editor's vim mode selects with plain keys: `v`, `V` or ⌃V, then motions such as `w` or `j`.
            /// Nothing about a key tells a motion from typing, so after one of those three every key asks for
            /// the selection to be read again.
            """
        #expect(!CodeDetector.isCode(text))
    }

    // MARK: - Context

    @Test func testAPlainWordTakenOutOfALineOfCodeIsCode() {
        let line = "let selection = try await readKeyboardSelection(key, settings: settings)"
        #expect(CodeDetector.isCode("selection", context: Self.context(line, selecting: "selection")))
    }

    @Test func testAPlainWordTakenOutOfACommentIsProse() {
        let line = "isVisual = false  // the keys that follow are typing again"
        #expect(!CodeDetector.isCode("typing", context: Self.context(line, selecting: "typing")))
    }

    @Test func testAPlainWordInACommentLineIsProse() {
        let line = "    /// Reads in a row that found nothing selected."
        #expect(!CodeDetector.isCode("nothing", context: Self.context(line, selecting: "nothing")))
    }

    @Test func testAPlainWordInRunningTextIsProse() {
        let line = "The popup stays small for short words and grows with longer passages."
        #expect(!CodeDetector.isCode("popup", context: Self.context(line, selecting: "popup")))
    }

    /// `return result` reads as two plain words; the lines around it tell that it is code.
    @Test func testALineThatCouldBeEitherGoesWithTheLinesAroundIt() {
        let text = """
            func sum(_ values: [Int]) -> Int {
                var result = 0
                for value in values { result += value }
                return result
            }
            """
        #expect(CodeDetector.isCode("return result", context: Self.context(text, selecting: "return result")))
        #expect(!CodeDetector.isCode("return result"))
    }

    // MARK: - Private

    /// The context an app would report for `selection` selected in `text`.
    private static func context(_ text: String, selecting selection: String) -> SelectionContext {
        let offset = (text as NSString).range(of: selection).location
        return SelectionContext(text: text, selectionOffset: offset)
    }
}
