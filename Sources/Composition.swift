// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Foundation

struct Composition {
    enum Form: Int32 {
        case hiragana = 6
        case katakana, halfKana, wideLatin, latin
    }

    private var form: Form?
    private var formatted: String?
    private var symbolOverride: Character?
    private var editing: EditTail?
    private var prefix = ""
    private var raw = ""
    private var suffix = ""
    private var word = ""
    private var adjusted: String?
    private var literal = false
    enum Continuation { case none, list, checkbox, code, ascii, number, path }
    private var context: Continuation
    private var inCode: Bool {
        (context == .code) != (suffix.filter { $0 == "`" }.count % 2 == 1)
    }

    var afterSpace: Continuation {
        if inCode { return .code }
        if isEmpty && afterDigit { return .number }
        if ["-", "*", "+"].contains(text) { return .list }
        if context == .list && text == "[" { return .checkbox }
        if expression || ((!raw.isEmpty || context == .ascii) && !japanese) { return .ascii }
        return .none
    }

    var afterNumber: Continuation {
        if isEmpty { return context }
        if inCode { return .code }
        if literal || (suffix.contains("/") && !useJapaneseMarks) { return .path }
        return .none
    }

    private var markdown: Bool {
        context == .code || suffix.contains("`") || prefix == "[[" || prefix == "![" || prefix == "~~"
            || suffix.contains("](") || suffix.contains("~~") || (context == .list && prefix == "[")
            || (context == .checkbox && suffix.hasPrefix("]"))
    }

    var selection: Selection?
    var pendingOperandSpace = false
    private var afterDigit = false

    init(afterDigit: Bool = false, context: Continuation = .none) {
        self.context = context
        self.afterDigit = afterDigit
        literal = context == .path
    }

    var isEmpty: Bool { prefix.isEmpty && raw.isEmpty && suffix.isEmpty }
    private var body: String { selection?.text ?? formatted ?? adjusted ?? word }
    private var japanese: Bool {
        body.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3040...0x30ff, 0x3400...0x9fff, 0x20000...0x323af: return true
            default: return false
            }
        }
    }

    private var expression: Bool {
        guard prefix.isEmpty, form == nil, formatted == nil, selection == nil else { return false }
        if context == .ascii && raw.count == 1 { return true }
        guard let op = suffix.first else { return false }
        if context == .number && raw.isEmpty { return "/+-*%=<>|&^".contains(op) }
        return raw.count == 1 && "/[(=+*%&|^<>{}".contains(op)
    }

    private var useJapaneseMarks: Bool {
        if markdown || expression { return false }
        if let form { return form == .hiragana || form == .katakana }
        if !raw.isEmpty { return japanese }
        if literal || afterDigit || context == .ascii { return false }
        if slash { return true }
        // A second mark can reveal a path or operator such as ~/ or !=.
        return !suffix.contains { "/@_=+*%&|^<>{}".contains($0) }
    }

    private var slash: Bool { prefix.isEmpty && raw.isEmpty && suffix == "/" }

    var text: String {
        if let selection, selection.isSymbol { return selection.text }
        if let mark = symbolOverride {
            return String(rendered.dropLast()) + String(mark)
        }
        return rendered
    }

    private var trailingSymbol: Character? {
        suffix.last ?? (raw.isEmpty ? prefix.last : nil)
    }

    private var rendered: String {
        if expression { return raw + suffix }
        let value = body
        guard !prefix.isEmpty || !suffix.isEmpty else { return value }
        guard useJapaneseMarks else { return prefix + value + suffix }
        return String(prefix.map(Symbols.display)) + value + String(suffix.map(Symbols.display))
    }

    mutating func apply(_ target: Form) -> Bool {
        if let key = trailingSymbol, let mark = Symbols.format(key, as: target) {
            selection = nil
            symbolOverride = mark
            return true
        }
        guard !raw.isEmpty, !literal else { return false }
        if target == .latin {
            formatted = raw
        } else {
            let tail = target != .wideLatin && editing?.japanese == true ? editing : nil
            guard let output = Engine.format(tail?.reading ?? raw, as: target, isReading: tail != nil) else {
                return false
            }
            formatted = (tail?.prefix ?? "") + output
        }
        selection = nil
        form = target
        return true
    }

    private mutating func clearForm() {
        form = nil
        formatted = nil
    }

    private mutating func updateWord() {
        clearForm()
        editing = nil
        adjusted = nil
        word = raw.isEmpty || literal ? raw : Engine.convert(raw)
        // Keep raw intact so the next letter can still turn the whole word into English.
        guard !literal, raw.count >= 5, word == raw else { return }
        adjusted = Engine.preview(raw)
    }

    var range: NSRange {
        guard let selection else { return NSRange(location: text.utf16.count, length: 0) }
        var range = selection.range
        if !selection.isSymbol { range.location += prefix.utf16.count }
        return range
    }

    private func symbolSelection(plainSpace: Bool) -> Selection? {
        guard let key = trailingSymbol, let options = Symbols.options(key) else { return nil }
        if let symbolOverride {
            if plainSpace && symbolOverride == key { return nil }
            return Selection(beforeSymbol: String(text.dropLast()), options: options, current: symbolOverride)
        }
        guard !literal, !afterDigit, context != .code else { return nil }
        let single = raw.isEmpty && prefix.count + suffix.count == 1
        if single {
            guard context != .ascii, !markdown || key == "`" else { return nil }
            // Markdown consumes the space after a list, quote, heading or code delimiter.
            if plainSpace && "-+*#>|`".contains(key) { return nil }
        } else if !useJapaneseMarks {
            return nil
        }
        return Selection(beforeSymbol: String(text.dropLast()), options: options)
    }

    mutating func startSelection(space: Bool, reverse: Bool = false) -> Bool {
        guard !expression || symbolOverride != nil else { return false }
        if let symbol = symbolSelection(plainSpace: space && !reverse) {
            selection = symbol
            return true
        }
        guard symbolOverride == nil, !raw.isEmpty else { return false }
        if let form {
            var copy = self
            guard form == .hiragana || form == .katakana || form == .halfKana,
                copy.apply(.hiragana), let kana = copy.formatted,
                !kana.unicodeScalars.contains(where: { $0.isASCII }),
                let state = Selection(raw, preview: kana, kanaPrefix: "")
            else { return false }
            selection = state
            return true
        }
        guard !literal, editing?.japanese != false,
            let state = Selection(raw, preview: word, adjusted: adjusted, kanaPrefix: editing?.prefix),
            !space || NSMaxRange(state.range) == body.utf16.count
        else { return false }
        selection = state
        return true
    }

    private mutating func restoreSpace(before ch: Character) -> Bool {
        guard raw.count == 1, prefix.isEmpty, form == nil, editing == nil else { return false }
        if suffix.isEmpty {
            // Keep ア！ until a following '=' disambiguates the operator.
            pendingOperandSpace = ch == "!"
            guard "+-*/%=<>&|^".contains(ch) else { return false }
        } else if suffix != "!" || ch != "=" {
            return false
        }

        selection = nil
        formatted = nil
        literal = true
        word = raw
        suffix = " " + suffix + String(ch)
        return true
    }

    // The caller inserts the completed segment and marks the new one in the same key event.
    mutating func append(_ ch: Character, afterOperandSpace: Bool = false) -> String? {
        var completed: String?
        if symbolOverride != nil || selection?.isSymbol == true {
            let previous = text
            let keepASCII = literal || previous == "/"
            let continuesCode = (context == .code) != (previous.filter { $0 == "`" }.count % 2 == 1)
            self = Composition(context: continuesCode ? .code : .none)
            literal = keepASCII
            _ = append(ch)
            return previous
        }
        if afterOperandSpace && restoreSpace(before: ch) { return nil }
        if inCode && suffix.count < 128 {
            suffix.append(ch)
            return nil
        }
        if raw.isEmpty && prefix.isEmpty && ((suffix == "!" && ch == "[") || (suffix == "~" && ch == "~")) {
            prefix = suffix + String(ch)
            suffix = ""
            return nil
        }
        // Keep Japanese punctuation outside a code span independent of its contents.
        if !isEmpty && !inCode && ((ch == "`") != suffix.hasSuffix("`")) {
            let previous = text
            self = Composition()
            _ = append(ch)
            return previous
        }
        let letter = ch.isLetter || (ch == "-" && !raw.isEmpty && suffix.isEmpty)
        // The next letter disambiguates a leading slash as a path or command.
        if letter && slash { literal = true }
        if !letter, let selection {
            formatted = selection.text
            self.selection = nil
        }
        let boundary = letter && (selection != nil || formatted != nil || !suffix.isEmpty)
        if boundary || prefix.count + raw.count + suffix.count >= 128 {
            // A digit is delivered directly, so an operator may start a new segment.
            let keepASCII = !useJapaneseMarks && (literal || !suffix.isEmpty)
            let next: Continuation = inCode ? .code : .none
            completed = text
            self = Composition(context: next)
            literal = keepASCII
            if inCode {
                suffix.append(ch)
                return completed
            }
        }
        if letter {
            afterDigit = false
            raw.append(ch)
            updateWord()
        } else if raw.isEmpty && suffix.isEmpty && "[(.".contains(ch) {
            prefix.append(ch)
        } else {
            suffix.append(ch)
        }
        return completed
    }

    var hasSuffix: Bool { !suffix.isEmpty || (raw.isEmpty && !prefix.isEmpty) }

    mutating func prepareForDigit() {
        if raw.isEmpty && (suffix.isEmpty || slash) { afterDigit = true }
    }

    mutating func backspace() {
        symbolOverride = nil
        if !suffix.isEmpty {
            suffix.removeLast()
        } else if !raw.isEmpty {
            if !literal && editing == nil { editing = Engine.editTail(raw, adjusted: adjusted != nil) }
            clearForm()
            if let unit = editing?.units.popLast(), let tail = editing, unit.length > 0, unit.length <= raw.count {
                raw.removeLast(unit.length)
                adjusted = nil
                word = tail.prefix + tail.reading
                if tail.units.isEmpty { editing = nil }
            } else {
                raw.removeLast()
                updateWord()
            }
        } else if !prefix.isEmpty {
            prefix.removeLast()
            if prefix == "!" || prefix == "~" {
                suffix = prefix
                prefix = ""
            }
        }
        if isEmpty { self = Composition() }
    }
}
