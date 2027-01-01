// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Foundation

private struct EditTail: Decodable {
    struct Unit: Decodable {
        let length: Int
        let text: String
    }
    let prefix: String
    let japanese: Bool
    var units: [Unit]

    var reading: String { units.map(\.text).joined() }

    static func load(_ raw: String, adjusted: Bool) -> Self? {
        guard let pointer = offline_edit_tail(raw, adjusted ? 1 : 0) else { return nil }
        defer { offline_free(pointer) }
        let decoder = JSONDecoder()
        return try? decoder.decode(Self.self, from: Data(bytes: pointer, count: strlen(pointer)))
    }
}

struct Composition {
    enum Form: Int32 { case hiragana = 6, katakana, halfKana, wideLatin, latin }
    private var form: Form?
    private var formatted: String?
    private var editing: EditTail?
    private static let japanese = Dictionary(uniqueKeysWithValues: zip(",.[]!?()~:;", "、。「」！？（）〜：；"))
    private var prefix = ""
    private var raw = ""
    private var suffix = ""
    private var word = ""
    private var adjusted: String?
    private var literal = false
    enum Continuation { case none, list, checkbox, code }
    private var context: Continuation
    private var inCode: Bool {
        (context == .code) != (suffix.filter { $0 == "`" }.count % 2 == 1)
    }

    var afterSpace: Continuation {
        if inCode { return .code }
        if ["-", "*", "+"].contains(text) { return .list }
        if context == .list && text == "[" { return .checkbox }
        return .none
    }

    var afterNumber: Continuation { inCode ? .code : .none }

    private var markdown: Bool {
        context == .code || suffix.contains("`") || prefix == "[[" || prefix == "![" ||
        prefix == "~~" || suffix.contains("](") || suffix.contains("~~") ||
        (context == .list && prefix == "[") || (context == .checkbox && suffix.hasPrefix("]"))
    }
    var selection: Selection?
    private var afterDigit = false

    init(afterDigit: Bool = false, context: Continuation = .none) {
        self.context = context
        self.afterDigit = afterDigit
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

    private var useJapaneseMarks: Bool {
        if markdown { return false }
        if let form { return form == .hiragana || form == .katakana }
        if !raw.isEmpty { return japanese }
        if literal || afterDigit { return false }
        // A second mark can reveal a path or operator such as ~/ or !=.
        return !suffix.contains { "/@_=+*%&|^<>{}".contains($0) }
    }

    var text: String {
        let value = body
        guard !prefix.isEmpty || !suffix.isEmpty else { return value }
        guard useJapaneseMarks else { return prefix + value + suffix }
        func mapped(_ marks: String) -> String {
            String(marks.map { Self.japanese[$0] ?? $0 })
        }
        return mapped(prefix) + value + mapped(suffix)
    }

    mutating func apply(_ target: Form) -> Bool {
        guard !raw.isEmpty, !literal else { return false }
        if target == .latin {
            formatted = raw
        } else {
            let tail = target != .wideLatin && editing?.japanese == true ? editing : nil
            guard let output = offline_form(tail?.reading ?? raw, target.rawValue, tail == nil ? 0 : 1) else { return false }
            defer { offline_free(output) }
            formatted = (tail?.prefix ?? "") + String(cString: output)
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
        word = raw.isEmpty || literal ? raw : convert(raw)
        // Keep raw intact so the next letter can still turn the whole word into English.
        guard !literal, raw.count >= 5, word == raw, let display = offline_preview(raw) else { return }
        defer { offline_free(display) }
        adjusted = String(cString: display)
    }

    var range: NSRange {
        guard let selection else { return NSRange(location: text.utf16.count, length: 0) }
        var range = selection.range
        range.location += prefix.utf16.count
        return range
    }

    mutating func startSelection(space: Bool) -> Bool {
        if let form {
            var copy = self
            guard form == .hiragana || form == .katakana || form == .halfKana,
                  copy.apply(.hiragana), let kana = copy.formatted,
                  !kana.unicodeScalars.contains(where: { $0.isASCII }),
                  let state = Selection(raw, preview: kana, kanaPrefix: "") else { return false }
            selection = state
            return true
        }
        guard !literal, editing?.japanese != false,
              let state = Selection(raw, preview: word, adjusted: adjusted, kanaPrefix: editing?.prefix),
              !space || NSMaxRange(state.range) == body.utf16.count else { return false }
        selection = state
        return true
    }

    // The caller inserts the completed segment and marks the new one in the same key event.
    mutating func append(_ ch: Character) -> String? {
        var completed: String?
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
        let boundary = letter && (selection != nil || form != nil || !suffix.isEmpty)
        if boundary || prefix.count + raw.count + suffix.count >= 128 {
            // A digit is delivered directly, so an operator may start a new segment.
            let keepASCII = !useJapaneseMarks && (literal || !suffix.isEmpty)
            let next: Continuation = inCode ? .code : .none
            completed = text
            self = Composition(context: next)
            literal = keepASCII
            if inCode { suffix.append(ch); return completed }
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
        if raw.isEmpty && suffix.isEmpty { afterDigit = true }
    }

    mutating func backspace() {
        if !suffix.isEmpty {
            suffix.removeLast()
        } else if !raw.isEmpty {
            if !literal && editing == nil { editing = EditTail.load(raw, adjusted: adjusted != nil) }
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
            if prefix == "!" || prefix == "~" { suffix = prefix; prefix = "" }
        }
        if isEmpty { self = Composition() }
    }
}
