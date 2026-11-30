//
//  KeyboardSelectionTrackerTests.swift
//  GlossTests
//
//  Created by Lorpaves on 2026/11/16.
//

import Foundation
import Testing
@testable import Gloss

struct KeyboardSelectionTrackerTests {
    // MARK: - Select all

    @Test func testSelectAllIsReadAsSoonAsItIsPressed() {
        var tracker = KeyboardSelectionTracker()
        #expect(tracker.keyDown(keyCode: 0, characters: "a", modifiers: .command, isRepeat: false) == .selectAll)
    }

    @Test func testHoldingSelectAllIsReadOnce() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: 0, characters: "a", modifiers: .command, isRepeat: false)
        #expect(tracker.keyDown(keyCode: 0, characters: "a", modifiers: .command, isRepeat: true) == nil)
    }

    // MARK: - Extending with Shift

    @Test func testExtendedSelectionIsReadWhenShiftIsLetGo() {
        var tracker = KeyboardSelectionTracker()
        #expect(tracker.keyDown(keyCode: Self.right, characters: nil, modifiers: .shift, isRepeat: false) == nil)
        #expect(tracker.keyDown(keyCode: Self.right, characters: nil, modifiers: .shift, isRepeat: true) == nil)
        #expect(tracker.modifiersChanged(to: []) == .extend)
    }

    @Test func testLettingShiftGoIsReportedOnce() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.right, characters: nil, modifiers: .shift, isRepeat: false)
        _ = tracker.modifiersChanged(to: [])
        #expect(tracker.modifiersChanged(to: []) == nil)
    }

    /// ⌥ comes and goes while the user switches between extending by character and by word.
    @Test func testOtherModifiersChangingKeepTheSelectionGoing() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.right, characters: nil, modifiers: [.shift, .option], isRepeat: false)
        #expect(tracker.modifiersChanged(to: .shift) == nil)
        #expect(tracker.modifiersChanged(to: []) == .extend)
    }

    @Test func testShiftAloneSelectsNothing() {
        var tracker = KeyboardSelectionTracker()
        #expect(tracker.modifiersChanged(to: .shift) == nil)
        #expect(tracker.modifiersChanged(to: []) == nil)
    }

    @Test func testTypingOverTheSelectionLeavesNothingToRead() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.right, characters: nil, modifiers: .shift, isRepeat: false)
        _ = tracker.keyDown(keyCode: 0, characters: "A", modifiers: .shift, isRepeat: false)
        #expect(tracker.modifiersChanged(to: []) == nil)
    }

    // MARK: - Vim's visual mode

    @Test func testMotionsAfterVAskForTheSelectionAgain() {
        var tracker = KeyboardSelectionTracker()
        #expect(tracker.keyDown(keyCode: Self.v, characters: "v", modifiers: [], isRepeat: false) == .visual)
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == .visual)
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: true) == .visual)
    }

    @Test func testTypingWithoutVAsksForNothing() {
        var tracker = KeyboardSelectionTracker()
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == nil)
    }

    /// An editor may report nothing for `v` itself; the motion after it still has to count.
    @Test func testOneEmptyReadKeepsMotionsCounting() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.v, characters: "v", modifiers: [], isRepeat: false)
        tracker.visualSelectionWasRead(found: false)
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == .visual)
    }

    @Test func testKeysAreTypingAgainAfterAFewEmptyReads() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.v, characters: "v", modifiers: [], isRepeat: false)
        for _ in 0..<3 {
            tracker.visualSelectionWasRead(found: false)
        }
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == nil)
    }

    @Test func testAFoundSelectionStartsTheCountOfEmptyReadsOver() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.v, characters: "v", modifiers: [], isRepeat: false)
        tracker.visualSelectionWasRead(found: false)
        tracker.visualSelectionWasRead(found: false)
        tracker.visualSelectionWasRead(found: true)
        tracker.visualSelectionWasRead(found: false)
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == .visual)
    }

    @Test func testKeysAreTypingAgainOnceAClickEndsTheVisualSelection() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.v, characters: "v", modifiers: [], isRepeat: false)
        tracker.visualSelectionEnded()
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == nil)
    }

    /// ⌘C copies a visual selection and leaves it as it is.
    @Test func testShortcutsDuringAVisualSelectionAskForNothing() {
        var tracker = KeyboardSelectionTracker()
        _ = tracker.keyDown(keyCode: Self.v, characters: "v", modifiers: [], isRepeat: false)
        #expect(tracker.keyDown(keyCode: 8, characters: "c", modifiers: .command, isRepeat: false) == nil)
        #expect(tracker.keyDown(keyCode: Self.w, characters: "w", modifiers: [], isRepeat: false) == .visual)
    }

    // MARK: - Private

    private static let right: UInt16 = 124
    private static let v: UInt16 = 9
    private static let w: UInt16 = 13
}
