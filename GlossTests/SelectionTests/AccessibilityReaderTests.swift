//
//  AccessibilityReaderTests.swift
//  GlossTests
//
//  Created by Lorpaves on 2026/11/13.
//

import Foundation
import Testing
@testable import Gloss

struct AccessibilityReaderTests {
    // MARK: - Chromium browsers

    @Test func testChromiumBrowserIsRecognized() throws {
        let bundle = try makeAppBundle(framework: "Google Chrome Framework.framework", urlSchemes: ["http", "https"])
        defer { removeAppBundle(bundle) }
        #expect(AccessibilityReader.isChromiumBrowser(bundleURL: bundle))
    }

    @Test func testElectronAppIsNotTreatedAsABrowser() throws {
        let bundle = try makeAppBundle(framework: "Electron Framework.framework", urlSchemes: ["slack"])
        defer { removeAppBundle(bundle) }
        #expect(!AccessibilityReader.isChromiumBrowser(bundleURL: bundle))
    }

    @Test func testBrowserWithoutChromiumIsNotTreatedAsChromium() throws {
        let bundle = try makeAppBundle(framework: nil, urlSchemes: ["http", "https"])
        defer { removeAppBundle(bundle) }
        #expect(!AccessibilityReader.isChromiumBrowser(bundleURL: bundle))
    }

    @Test func testMissingBundleIsNotABrowser() {
        #expect(!AccessibilityReader.isChromiumBrowser(bundleURL: nil))
    }

    // MARK: - Context of a selection

    @Test func testContextCoversTheLinesAroundTheSelection() {
        let range = AccessibilityReader.contextRange(
            from: CFRange(location: 100, length: 40),
            through: CFRange(location: 260, length: 30),
            ownLine: CFRange(location: 180, length: 50),
            selected: CFRange(location: 190, length: 8),
            maximumLength: 4000
        )
        #expect(range?.location == 100)
        #expect(range?.length == 190)
    }

    @Test func testContextShrinksToTheSelectionsLineWhenTheLinesAroundItAreTooLong() {
        let range = AccessibilityReader.contextRange(
            from: CFRange(location: 0, length: 9000),
            through: CFRange(location: 9050, length: 20),
            ownLine: CFRange(location: 9000, length: 50),
            selected: CFRange(location: 9010, length: 5),
            maximumLength: 4000
        )
        #expect(range?.location == 9000)
        #expect(range?.length == 50)
    }

    /// An app without a line for a position answers `NSNotFound`; adding to it used to crash Gloss.
    @Test(arguments: [NSNotFound, Int.max, -1, Int.min])
    func testALineNumberThatCannotBeOneIsNotCountedWith(line: Int) {
        #expect(!AccessibilityReader.isUsableLineNumber(line))
    }

    @Test(arguments: [
        CFRange(location: NSNotFound, length: 0),
        CFRange(location: 0, length: Int.max),
        CFRange(location: -1, length: 10),
        CFRange(location: 10, length: -5)
    ])
    func testRangesThatMakeNoSenseGiveNoContext(nonsense: CFRange) {
        let line = CFRange(location: 100, length: 40)
        let selected = CFRange(location: 110, length: 5)
        #expect(AccessibilityReader.contextRange(from: nonsense, through: line, ownLine: line, selected: selected, maximumLength: 4000) == nil)
        #expect(AccessibilityReader.contextRange(from: line, through: nonsense, ownLine: line, selected: selected, maximumLength: 4000) == nil)
        #expect(AccessibilityReader.contextRange(from: line, through: line, ownLine: line, selected: nonsense, maximumLength: 4000) == nil)
    }

    @Test func testASelectionOutsideTheLinesGivesNoContext() {
        let line = CFRange(location: 100, length: 40)
        let selected = CFRange(location: 500, length: 5)
        #expect(AccessibilityReader.contextRange(from: line, through: line, ownLine: line, selected: selected, maximumLength: 4000) == nil)
    }

    // MARK: - Private

    /// Builds a minimal app bundle in its own temporary folder.
    private func makeAppBundle(framework: String?, urlSchemes: [String]) throws -> URL {
        let bundle = FileManager.default.temporaryDirectory.appending(path: "test_\(UUID().uuidString)/Test.app")
        let contents = bundle.appending(path: "Contents")
        try FileManager.default.createDirectory(
            at: contents.appending(path: "Frameworks/\(framework ?? "")"),
            withIntermediateDirectories: true
        )
        let info: [String: Any] = [
            "CFBundleIdentifier": "com.example.test-\(UUID().uuidString)",
            "CFBundleURLTypes": [["CFBundleURLSchemes": urlSchemes]]
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: contents.appending(path: "Info.plist"))
        return bundle
    }

    private func removeAppBundle(_ bundle: URL) {
        try? FileManager.default.removeItem(at: bundle.deletingLastPathComponent())
    }
}
