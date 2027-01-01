// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors

struct SymbolRules {
    enum Body {
        case automatic(String)
        case formatted(Composition.Form, String)
        case selected(String, form: Composition.Form?)

        var text: String {
            switch self {
            case .automatic(let text), .formatted(_, let text), .selected(let text, _): return text
            }
        }

        var form: Composition.Form? {
            switch self {
            case .automatic: return nil
            case .formatted(let form, _): return form
            case .selected(_, let form): return form
            }
        }
    }

    let prefix: String
    let raw: String
    let suffix: String
    let body: Body
    let selectedText: String?
    let context: Composition.Continuation
    let literal: Bool
    let afterDigit: Bool
    let selecting: Bool

    var inCode: Bool {
        (context == .code) != (suffix.filter { $0 == "`" }.count % 2 == 1)
    }

    var markdown: Bool {
        context == .code || suffix.contains("`") || prefix == "[[" || prefix == "![" ||
        prefix == "~~" || suffix.contains("](") || suffix.contains("~~") ||
        (context == .list && prefix == "[") || (context == .checkbox && suffix.hasPrefix("]"))
    }

    var japanese: Bool {
        (selectedText ?? body.text).unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3040...0x30ff, 0x3400...0x9fff, 0x20000...0x323af: return true
            default: return false
            }
        }
    }

    var expression: Bool {
        guard prefix.isEmpty, case .automatic = body, !selecting else { return false }
        if context == .ascii && raw.count == 1 { return true }
        guard let op = suffix.first else { return false }
        if context == .number && raw.isEmpty { return "/+-*%=<>|&^".contains(op) }
        return raw.count == 1 && "/[(=+*%&|^<>{}".contains(op)
    }

    var slash: Bool { prefix.isEmpty && raw.isEmpty && suffix == "/" }

    var useJapaneseMarks: Bool {
        if markdown || expression { return false }
        if let form = body.form { return form == .hiragana || form == .katakana }
        if !raw.isEmpty { return japanese }
        if literal || afterDigit || context == .ascii { return false }
        if slash { return true }
        return !suffix.contains { "/@_=+*%&|^<>{}".contains($0) }
    }

    func afterSpace(text: String, isEmpty: Bool) -> Composition.Continuation {
        if inCode { return .code }
        if isEmpty && afterDigit { return .number }
        if ["-", "*", "+"].contains(text) { return .list }
        if context == .list && text == "[" { return .checkbox }
        if expression || ((!raw.isEmpty || context == .ascii) && !japanese) { return .ascii }
        return .none
    }

    func afterNumber(isEmpty: Bool) -> Composition.Continuation {
        if isEmpty { return context }
        if inCode { return .code }
        if literal || (suffix.contains("/") && !useJapaneseMarks) { return .path }
        return .none
    }

    enum SpaceDecision { case keep, waitForEquals, restore }

    func spaceDecision(before ch: Character, editing: Bool) -> SpaceDecision {
        guard raw.count == 1, prefix.isEmpty, body.form == nil, !editing else { return .keep }
        if suffix.isEmpty {
            if ch == "!" { return .waitForEquals }
            return "+-*/%=<>&|^".contains(ch) ? .restore : .keep
        }
        return suffix == "!" && ch == "=" ? .restore : .keep
    }

    func canSelectSymbol(_ key: Character, plainSpace: Bool) -> Bool {
        guard !literal, !afterDigit, context != .code else { return false }
        if raw.isEmpty && prefix.count + suffix.count == 1 {
            guard context != .ascii, !markdown || key == "`" else { return false }
            return !plainSpace || !"-+*#>|`".contains(key)
        }
        return useJapaneseMarks
    }

    enum AppendDecision {
        case finishSymbol
        case code
        case combinePrefix
        case finishCodeBoundary
        case append(letter: Bool, startsPath: Bool, finish: Bool)
    }

    func appendDecision(_ ch: Character, symbolSelected: Bool, symbolOverride: Bool) -> AppendDecision {
        if symbolOverride || symbolSelected { return .finishSymbol }
        if inCode && suffix.count < 128 { return .code }
        if raw.isEmpty && prefix.isEmpty && ((suffix == "!" && ch == "[") || (suffix == "~" && ch == "~")) {
            return .combinePrefix
        }
        if !(prefix.isEmpty && raw.isEmpty && suffix.isEmpty) && !inCode && ((ch == "`") != suffix.hasSuffix("`")) {
            return .finishCodeBoundary
        }
        let letter = ch.isLetter || (ch == "-" && !raw.isEmpty && suffix.isEmpty)
        let hasExplicitBody: Bool
        if case .automatic = body { hasExplicitBody = false } else { hasExplicitBody = true }
        let boundary = letter && (selecting || hasExplicitBody || !suffix.isEmpty)
        return .append(letter: letter, startsPath: letter && slash,
                       finish: boundary || prefix.count + raw.count + suffix.count >= 128)
    }
}
