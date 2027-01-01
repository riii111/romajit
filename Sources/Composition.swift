// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Foundation

struct Composition {
    enum Form: Int32 { case hiragana = 6, katakana, halfKana, wideLatin, latin }
    private var bodyState: SymbolRules.Body = .automatic("")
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
    private var rules: SymbolRules {
        SymbolRules(prefix: prefix, raw: raw, suffix: suffix, body: bodyState,
                    selectedText: selection?.text, context: context, literal: literal,
                    afterDigit: afterDigit, selecting: selection != nil)
    }
    private var inCode: Bool { rules.inCode }

    var afterSpace: Continuation { rules.afterSpace(text: text, isEmpty: isEmpty) }
    var afterNumber: Continuation { rules.afterNumber(isEmpty: isEmpty) }

    var selection: Selection?
    var pendingOperandSpace = false
    private var afterDigit = false

    init(afterDigit: Bool = false, context: Continuation = .none) {
        self.context = context
        self.afterDigit = afterDigit
        literal = context == .path
    }

    var isEmpty: Bool { prefix.isEmpty && raw.isEmpty && suffix.isEmpty }
    private var body: String { selection?.text ?? bodyState.text }
    private var expression: Bool { rules.expression }
    private var useJapaneseMarks: Bool { rules.useJapaneseMarks }
    private var slash: Bool { rules.slash }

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
            bodyState = .formatted(target, raw)
        } else {
            let tail = target != .wideLatin && editing?.japanese == true ? editing : nil
            guard let output = Engine.format(tail?.reading ?? raw, as: target, isReading: tail != nil) else { return false }
            bodyState = .formatted(target, (tail?.prefix ?? "") + output)
        }
        selection = nil
        return true
    }

    private mutating func clearForm() {
        bodyState = .automatic(adjusted ?? word)
    }

    private mutating func updateWord() {
        clearForm()
        editing = nil
        adjusted = nil
        word = raw.isEmpty || literal ? raw : Engine.convert(raw)
        // Keep raw intact so the next letter can still turn the whole word into English.
        if !literal, raw.count >= 5, word == raw { adjusted = Engine.preview(raw) }
        bodyState = .automatic(adjusted ?? word)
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
        guard rules.canSelectSymbol(key, plainSpace: plainSpace) else { return nil }
        return Selection(beforeSymbol: String(text.dropLast()), options: options)
    }

    mutating func startSelection(space: Bool, reverse: Bool = false) -> Bool {
        guard !expression || symbolOverride != nil else { return false }
        if let symbol = symbolSelection(plainSpace: space && !reverse) {
            selection = symbol
            return true
        }
        guard symbolOverride == nil, !raw.isEmpty else { return false }
        if let form = bodyState.form {
            var copy = self
            guard form == .hiragana || form == .katakana || form == .halfKana,
                  copy.apply(.hiragana), case .formatted(_, let kana) = copy.bodyState,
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

    private mutating func restoreSpace(before ch: Character) -> Bool {
        switch rules.spaceDecision(before: ch, editing: editing != nil) {
        case .keep: return false
        case .waitForEquals:
            pendingOperandSpace = true
            return false
        case .restore: break
        }

        selection = nil
        bodyState = .automatic(raw)
        literal = true
        word = raw
        suffix = " " + suffix + String(ch)
        return true
    }

    // The caller inserts the completed segment and marks the new one in the same key event.
    mutating func append(_ ch: Character, afterOperandSpace: Bool = false) -> String? {
        var completed: String?
        let decision = rules.appendDecision(ch, symbolSelected: selection?.isSymbol == true,
                                            symbolOverride: symbolOverride != nil)
        if case .finishSymbol = decision {
            let previous = text
            let keepASCII = literal || previous == "/"
            let continuesCode = (context == .code) != (previous.filter { $0 == "`" }.count % 2 == 1)
            self = Composition(context: continuesCode ? .code : .none)
            literal = keepASCII
            _ = append(ch)
            return previous
        }
        if afterOperandSpace && restoreSpace(before: ch) { return nil }
        let letter: Bool
        let finish: Bool
        switch decision {
        case .finishSymbol:
            preconditionFailure("Symbol boundary was already handled")
        case .code:
            suffix.append(ch)
            return nil
        case .combinePrefix:
            prefix = suffix + String(ch)
            suffix = ""
            return nil
        case .finishCodeBoundary:
            let previous = text
            self = Composition()
            _ = append(ch)
            return previous
        case .append(let isLetter, let startsPath, let endsSegment):
            letter = isLetter
            finish = endsSegment
            if startsPath { literal = true }
        }
        if !letter, let selection {
            bodyState = .selected(selection.text, form: bodyState.form)
            self.selection = nil
        }
        if finish {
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
                bodyState = .automatic(word)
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
