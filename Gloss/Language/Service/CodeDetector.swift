//
//  CodeDetector.swift
//  Gloss
//
//  Created by Lorpaves on 2026/11/30.
//

import Foundation

/// Tells source code from prose, so that selecting code brings up no translation.
///
/// The selection itself usually tells: operators, braces, calls and names written `likeThis` or `like_this`
/// outweigh its plain words. A comment is prose once its marker is taken off. A word or two taken out of a line
/// can be either (`settings` is a word and a variable), so then the lines around the selection decide, where the
/// app reports them: in a line of code they are code, in a comment or in running text they aren't.
internal enum CodeDetector {
    // MARK: - Types

    /// What a line reads as.
    private enum Reading {
        case code
        case prose
        /// A few plain words, which could be either.
        case either
    }

    /// What a word of a line (the characters between two spaces) is.
    private enum Token {
        /// A plain word, punctuation around it aside.
        case word
        /// A name as code writes it (`likeThis`, `like_this`, `utf8`, `self.name`), which prose may mention too.
        case name
        /// Something with the symbols of code in it.
        case symbols
        /// Numbers, links, dashes: neither prose nor code.
        case other
    }

    // MARK: - Properties

    /// Only this much of a long selection is looked at.
    private static let lineLimit = 200
    /// How many plain words a line without anything of code in it needs to count as prose for certain.
    private static let wordsOfCertainProse = 5

    /// Punctuation that opens or closes a word in prose. Quotation marks go either way round: German writes „so“,
    /// Danish »so«.
    private static let openers: Set<Character> = ["(", "[", "\"", "'", "“", "‘", "„", "‚", "«", "»", "‹", "›", "`", "*"]
    private static let closers: Set<Character> = [
        ")", "]", "\"", "'", "”", "’", "“", "‘", "»", "«", "›", "‹", "`", "*", ".", ",", ";", ":", "!", "?", "…"
    ]
    private static let codeSymbols: Set<Character> = [
        "{", "}", "[", "]", "(", ")", "<", ">", "=", "+", "*", "%", "&", "|", "^", "~", "\\", ";", ":", "@", "#", "$", "`"
    ]
    /// Symbols that also stand alone in prose: dashes, bullets, "A & B", "Home > About".
    private static let loneSymbolsOfProse: Set<String> = [
        "-", "–", "—", "&", "/", "+", "*", "•", "·", "|", ">", "<", "…", "...", "×", "~", "#", "@", "%"
    ]
    private static let arithmeticOperators: Set<String> = ["+", "-", "*", "/", "%"]
    /// Operators that only code writes inside a word (`a->b`, `Type::member`, `a&&b`).
    private static let joinedOperators = ["->", "=>", "::", "&&", "||", "!=", ":="]
    /// Words of programming languages that prose hardly uses.
    private static let keywords: Set<String> = [
        "func", "fn", "def", "struct", "enum", "const", "var", "elif", "nil", "null", "nullptr", "void", "int",
        "bool", "fileprivate", "inout", "typeof", "sizeof", "instanceof", "async", "await", "impl", "pub", "mut",
        "nonisolated", "typealias", "typedef", "namespace", "extends", "implements", "undefined", "None", "NaN",
        "printf", "println", "stdout", "stderr", "lambda"
    ]
    private static let typeKeywords: Set<String> = [
        "class", "struct", "enum", "protocol", "interface", "extension", "impl", "trait", "namespace", "typealias",
        "typedef", "actor", "module"
    ]
    private static let modifiers: Set<String> = [
        "public", "private", "internal", "fileprivate", "open", "final", "static", "abstract", "export", "default",
        "sealed", "indirect", "pub", "override", "mutating", "nonisolated", "required", "convenience", "async",
        "inline", "virtual", "extern", "unsafe"
    ]
    private static let functionKeywords: Set<String> = ["func", "fn", "def"]
    /// Commands a line of shell starts with, left out those that are everyday words (`open`, `make`, `go`).
    private static let commands: Set<String> = [
        "git", "npm", "npx", "yarn", "pnpm", "brew", "pip", "pip3", "python3", "cargo", "rustc", "xcodebuild",
        "xcrun", "docker", "kubectl", "curl", "wget", "ssh", "sudo", "chmod", "chown", "mkdir", "grep", "awk", "sed",
        "killall", "pkill", "apt", "apt-get", "clang", "gcc"
    ]
    /// Names with capitals inside them that prose uses as words.
    private static let properNouns: Set<String> = [
        "iphone", "ipad", "ipod", "imac", "ios", "ipados", "macos", "watchos", "tvos", "visionos", "icloud",
        "itunes", "imessage", "macbook", "airpods", "airdrop", "facetime", "quicktime", "voiceover", "javascript",
        "typescript", "github", "gitlab", "youtube", "openai", "chatgpt", "linkedin", "whatsapp", "paypal",
        "powerpoint", "playstation", "wordpress", "ebay", "devops", "wifi", "postgresql", "mysql", "tiktok"
    ]
    private static let declarationKeywords: Set<String> = ["let", "var", "const", "val"]
    private static let returnKeywords: Set<String> = ["return", "throw", "yield", "await"]
    private static let literals: Set<String> = [
        "nil", "null", "true", "false", "self", "this", "None", "True", "False", "undefined", "0", "1", "-1"
    ]
    /// Words that open a block in languages that close the line with a colon (Python).
    private static let blockOpeners: Set<String> = [
        "if", "elif", "else", "for", "while", "try", "except", "finally", "with", "match", "case", "switch", "do",
        "unless", "until", "foreach", "catch", "default"
    ]
    /// What follows `#` in code (`#include`, `#if`, `#selector`); `# ` with a space starts a comment or a heading.
    private static let directives: Set<String> = [
        "include", "import", "define", "undef", "if", "ifdef", "ifndef", "else", "elif", "endif", "pragma", "error",
        "warning", "selector", "available", "keyPath", "expect", "require", "region", "endregion", "Preview"
    ]
    /// Markers that start a comment, longest first.
    private static let commentMarkers = ["///", "//!", "//", "/**", "/*", "*/", "<!--", "-->", "\"\"\"", "'''", "#!", ";;"]
    /// Markers that only start a comment (or a list item, or a heading) when a space follows.
    private static let spacedCommentMarkers = ["#", "*", "--"]

    // MARK: - Detection

    /// Whether a selection is source code rather than prose.
    /// - Parameters:
    ///   - text: The selected text.
    ///   - context: The lines around it in its document, when its app reports them.
    internal static func isCode(_ text: String, context: SelectionContext? = nil) -> Bool {
        var code = 0
        var prose = 0
        for line in text.split(whereSeparator: \.isNewline).prefix(lineLimit) {
            guard let reading = reading(ofLine: line) else { continue }
            let weight = line.count { !$0.isWhitespace }
            switch reading {
            case .code:
                code += weight
            case .prose:
                prose += weight
            case .either:
                break
            }
        }
        // Lines that could be either go with the rest of the selection.
        if code > 0 || prose > 0 {
            return code >= prose
        }
        guard let context else { return false }
        return isInCode(context)
    }

    // MARK: - Private: context

    /// Whether the selection `context` is about sits in a line of code, outside of its comment.
    private static func isInCode(_ context: SelectionContext) -> Bool {
        let text = context.text as NSString
        let offset = min(max(context.selectionOffset, 0), text.length)
        let ownRange = text.lineRange(for: NSRange(location: offset, length: 0))
        let ownLine = text.substring(with: ownRange).trimmingCharacters(in: .newlines)[...]
        let column = offset - ownRange.location

        if commentBody(of: ownLine.drop(while: \.isWhitespace)) != nil {
            return false
        }
        var statement = ownLine
        if let comment = trailingCommentStart(in: ownLine) {
            if column >= ownLine.utf16.distance(from: ownLine.startIndex, to: comment) {
                return false
            }
            statement = ownLine[..<comment]
        }
        switch reading(ofStatement: statement) {
        case .code:
            return true
        case .prose:
            return false
        case .either, nil:
            break
        }
        // The line doesn't tell (`return result`, `break`): it is code where the lines around it are.
        var code = 0
        var prose = 0
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: .byLines) { line, range, _, _ in
            guard let line, range.location != ownRange.location else { return }
            let trimmed = line.drop(while: \.isWhitespace)
            guard !trimmed.isEmpty, commentBody(of: trimmed) == nil else { return }
            switch reading(ofStatement: trimmed) {
            case .code:
                code += 1
            case .prose:
                prose += 1
            case .either, nil:
                break
            }
        }
        return code > 0 && code >= prose
    }

    /// Where a comment starts after the code of a line (`x = 1  // note`, `x = 1  # note`).
    private static func trailingCommentStart(in line: Substring) -> Substring.Index? {
        var index = line.startIndex
        var previous: Character = " "
        while index < line.endIndex {
            let character = line[index]
            let next = line.index(after: index)
            if next < line.endIndex {
                let pair = String(line[index...next])
                // "//" after a colon belongs to a link.
                if (pair == "//" && previous != ":") || pair == "/*" {
                    return index
                }
                if character == "#", previous.isWhitespace, line[next].isWhitespace {
                    return index
                }
            }
            previous = character
            index = next
        }
        return nil
    }

    // MARK: - Private: lines

    /// What a line of a selection reads as; `nil` for a line without anything to read.
    private static func reading(ofLine line: Substring) -> Reading? {
        let trimmed = line.drop(while: \.isWhitespace)
        guard !trimmed.isEmpty else { return nil }
        guard let comment = commentBody(of: trimmed) else {
            return reading(ofStatement: trimmed)
        }
        // A comment is prose unless it reads as code (code that was commented out).
        switch reading(ofStatement: comment) {
        case .code:
            return .code
        case .prose, .either:
            return .prose
        case nil:
            return nil
        }
    }

    /// The text of a comment line without its marker; `nil` when the line isn't a comment.
    private static func commentBody(of trimmed: Substring) -> Substring? {
        var body: Substring?
        if let marker = commentMarkers.first(where: { trimmed.hasPrefix($0) }) {
            body = trimmed.dropFirst(marker.count)
        } else if let marker = spacedCommentMarkers.first(where: { trimmed.hasPrefix($0) }) {
            // Several "#" mark a heading in Markdown, or a comment in scripts, the way one does.
            let rest = marker == "#" ? trimmed.drop(while: { $0 == "#" }) : trimmed.dropFirst(marker.count)
            if rest.first?.isWhitespace ?? true {
                body = rest
            }
        }
        guard var body else { return nil }
        for closing in ["*/", "-->"] where body.hasSuffix(closing) {
            body = body.dropLast(closing.count)
        }
        return body
    }

    /// What a line reads as, comment marker aside: code when what it has of code outweighs its plain words.
    ///
    /// What only code writes (a call, an assignment, a brace) counts three times what prose may show too (a name
    /// such as `likeThis`, a line ending in a semicolon), and code it is when twice that sum reaches the number
    /// of plain words: one call among a dozen words is a sentence about code. A few plain words that are neither
    /// are left open, for the lines around them to decide.
    private static func reading(ofStatement statement: Substring) -> Reading? {
        let tokens = statement.split(whereSeparator: \.isWhitespace)
        guard !tokens.isEmpty else { return nil }
        var words = 0
        var hints = 0
        for token in tokens {
            switch kind(of: token) {
            case .word:
                words += 1
                if keywords.contains(String(core(of: token))) {
                    hints += 1
                }
            case .name, .symbols:
                hints += 1
            case .other:
                break
            }
        }
        let bare = tokens.map { String(core(of: $0)) }
        if statementEnd(of: tokens) == ";" {
            hints += 1
        }
        if statementEnd(of: tokens) == ":", blockOpeners.contains(bare[0]) {
            hints += 2
        }
        // A member with nothing before its period (`.visual`, `.padding`) weighs more than a file ending (".dmg").
        hints += tokens.count { isMember($0) }
        // One "+" or "-" standing alone is prose ("Tap + to add", a list item); several are arithmetic.
        let operators = tokens.count { arithmeticOperators.contains(String($0)) }
        if operators >= 2 {
            hints += operators
        }
        let marks = marks(in: tokens, bare: bare)
        // Without a mark, names and the like have to make up at least half of the line: prose names products
        // (`macOS`, `C++`) and files too.
        let isCode = marks > 0 ? (3 * marks + hints) * 2 >= words : hints > 0 && hints >= words
        if isCode {
            return .code
        }
        return words >= wordsOfCertainProse ? .prose : .either
    }

    /// Counts what only code writes: calls, assignments, braces, tags, declarations.
    /// - Parameters:
    ///   - tokens: The words of the line.
    ///   - bare: The same without the punctuation around them.
    private static func marks(in tokens: [Substring], bare: [String]) -> Int {
        var marks = 0
        for token in tokens where !isLink(token) && !token.hasPrefix("`") {
            if hasCall(token) { marks += 1 }
            if token.contains("=") || token.contains("{") || token.contains("}") { marks += 1 }
            if token.count > 2, joinedOperators.contains(where: { token.contains($0) }) { marks += 1 }
            if hasTag(token) || token.contains("\":") || hasEscape(token) { marks += 1 }
            if isDirective(token) || token == "lambda" { marks += 1 }
        }
        // A shell prompt or a command.
        if tokens.count >= 2, tokens[0] == "$" || commands.contains(bare[0]) {
            marks += 1
        }
        if bare[0] == "for", bare.contains("in"), statementEnd(of: tokens) == ":" {
            marks += 1
        }
        if bare[0] == "import", (2...4).contains(bare.count), !".!?".contains(statementEnd(of: tokens)) {
            marks += 1
        }
        if bare[0] == "from", bare.contains("import") {
            marks += 1
        }
        if bare.count == 2, returnKeywords.contains(bare[0]), literals.contains(bare[1]) {
            marks += 1
        }
        for (index, word) in bare.enumerated().dropLast() {
            let leadsTheLine = tokens[..<index].allSatisfy { modifiers.contains(String($0)) || $0.hasPrefix("@") }
            guard leadsTheLine else { break }
            if functionKeywords.contains(word) {
                marks += 1
            } else if typeKeywords.contains(word), bare[index + 1].first.map({ $0.isUppercase || $0 == "_" }) ?? false {
                marks += 1
            } else if declarationKeywords.contains(word), tokens[index + 1].hasSuffix(":") {
                // `let name: Type`
                marks += 1
            }
        }
        return marks
    }

    private static func statementEnd(of tokens: [Substring]) -> Character {
        tokens.last?.last ?? " "
    }

    // MARK: - Private: tokens

    /// A token without the quotes, brackets and sentence punctuation around it.
    private static func core(of token: Substring) -> Substring {
        var core = token
        while let first = core.first, openers.contains(first) { core = core.dropFirst() }
        while let last = core.last, closers.contains(last) { core = core.dropLast() }
        return core
    }

    private static func kind(of token: Substring) -> Token {
        if isLink(token) {
            return .other
        }
        let core = core(of: token)
        guard core.contains(where: { $0.isLetter || $0.isNumber }), let first = core.first, let last = core.last else {
            if loneSymbolsOfProse.contains(String(token)) || !token.contains(where: codeSymbols.contains) {
                return .other
            }
            return .symbols
        }
        // Text in scripts written without spaces arrives as one long token, parentheses and all.
        if core.contains(where: { $0.isLetter && !$0.isASCII }),
           !core.contains(where: { "={};<>\\|_".contains($0) }) {
            return .word
        }
        if core.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" || $0 == "-" }), first.isLetter, last.isLetter {
            return isWrittenAsName(core) && !properNouns.contains(core.lowercased()) ? .name : .word
        }
        // Numbers, with whatever comes with them: "$49.99", "50%", "10:30", "2026-11-30".
        if core.contains(where: \.isNumber), !core.contains(where: \.isLetter) {
            return .other
        }
        if isAbbreviation(core) || isAlternative(core) || isOrdinal(core) {
            return .word
        }
        return core.contains(where: codeSymbols.contains) ? .symbols : .name
    }

    /// `likeThis`, `LikeThis` or `NSLikeThis`: capitals inside a word.
    private static func isWrittenAsName(_ word: Substring) -> Bool {
        var previous: Character?
        var capitalsInARow = 0
        for character in word {
            if character.isUppercase {
                if previous?.isLowercase ?? false { return true }
                capitalsInARow += 1
            } else {
                if character.isLowercase, capitalsInARow >= 2, previous?.isUppercase ?? false { return true }
                capitalsInARow = 0
            }
            previous = character
        }
        return false
    }

    /// "e.g", "i.e", "U.S", "a.m": short runs of letters with periods between them.
    private static func isAbbreviation(_ word: Substring) -> Bool {
        let parts = word.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count >= 2 && parts.allSatisfy { !$0.isEmpty && $0.count <= 2 && $0.allSatisfy(\.isLetter) }
    }

    /// "and/or", "client/server", "Q&A": two plain words with a slash or an ampersand between them.
    private static func isAlternative(_ word: Substring) -> Bool {
        let parts = word.split(omittingEmptySubsequences: false) { $0 == "/" || $0 == "&" }
        return parts.count == 2 && parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isLetter) && !isWrittenAsName($0) }
    }

    /// "2nd", "3D", "4K": a number with a letter or two after it.
    private static func isOrdinal(_ word: Substring) -> Bool {
        let letters = word.drop(while: \.isNumber)
        return letters.count < word.count && (1...2).contains(letters.count) && letters.allSatisfy(\.isLetter)
    }

    /// A web address or an email address by itself; `REPO="https://…"` holds one and is code.
    private static func isLink(_ token: Substring) -> Bool {
        let start = token.drop(while: openers.contains)
        let scheme = start.prefix(while: { $0.isASCII && $0.isLetter })
        if !scheme.isEmpty, start.dropFirst(scheme.count).hasPrefix("://") {
            return true
        }
        return token.contains("@") && token.contains(".") && !token.hasPrefix("@") && !token.contains("=")
    }

    /// A name with a parenthesis right after it: `read(`, `items.map(`. Not "word(s)", not "section 2(a)", and not
    /// text in scripts that put no space before a parenthesis.
    private static func hasCall(_ token: Substring) -> Bool {
        var nameStart: Character?
        var index = token.startIndex
        while index < token.endIndex {
            let character = token[index]
            if character.isASCII, character.isLetter || character.isNumber || character == "_" {
                nameStart = nameStart ?? character
            } else {
                if character == "(", let nameStart, nameStart.isLetter || nameStart == "_" {
                    let inside = token[token.index(after: index)...].prefix(while: { $0 != ")" })
                    if !["s", "es", "ies"].contains(String(inside)) || !token.contains(")") {
                        return true
                    }
                }
                nameStart = nil
            }
            index = token.index(after: index)
        }
        return false
    }

    /// `<div>`, `</p>`, `Array<Int>`, `<stdio.h>`: an angle bracket with a name right after it.
    private static func hasTag(_ token: Substring) -> Bool {
        guard let open = token.firstIndex(of: "<") else { return false }
        let next = token.index(after: open)
        return next < token.endIndex && (token[next].isLetter || token[next] == "/" || token[next] == "!")
    }

    /// `\n`, `\(name)`, `\"`.
    private static func hasEscape(_ token: Substring) -> Bool {
        guard let slash = token.firstIndex(of: "\\") else { return false }
        let next = token.index(after: slash)
        return next < token.endIndex && (token[next].isLetter || "(\"\\".contains(token[next]))
    }

    /// `.padding`, `.visual:`: a member with nothing before its period.
    private static func isMember(_ token: Substring) -> Bool {
        token.first == "." && (token.dropFirst().first?.isLetter ?? false)
    }

    /// `#include`, `#if`, `#selector(`.
    private static func isDirective(_ token: Substring) -> Bool {
        token.first == "#" && directives.contains(String(token.dropFirst().prefix(while: \.isLetter)))
    }
}
