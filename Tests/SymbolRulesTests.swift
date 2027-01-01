func checkSymbolRules() {
    func rules(
        prefix: String = "", raw: String = "", suffix: String = "",
        body: SymbolRules.Body = .automatic, automaticText: String = "", selected: String? = nil,
        context: Composition.Continuation = .none, literal: Bool = false,
        afterDigit: Bool = false
    ) -> SymbolRules {
        SymbolRules(
            prefix: prefix, raw: raw, suffix: suffix, body: body, automaticText: automaticText,
            selectedText: selected, context: context, literal: literal, afterDigit: afterDigit)
    }

    let slash = rules(suffix: "/")
    precondition(slash.useJapaneseMarks)
    if case .append(letter: true, startsPath: true, finish: true) = slash.appendDecision("t") {
    } else {
        preconditionFailure()
    }
    precondition(!rules(suffix: "!=").useJapaneseMarks)
    precondition(!rules(prefix: "[", context: .list).useJapaneseMarks)
    precondition(rules(suffix: "-").afterSpace(text: "-", isEmpty: false) == .list)
    precondition(rules(prefix: "[", context: .list).afterSpace(text: "[", isEmpty: false) == .checkbox)
    precondition(rules(suffix: "/", literal: true).afterNumber(isEmpty: false) == .path)
    precondition(rules(prefix: "[", raw: "kanji", suffix: "]", automaticText: "感じ").useJapaneseMarks)
    precondition(!rules(raw: "a", suffix: "/", automaticText: "あ").useJapaneseMarks)
    precondition(rules(raw: "a", suffix: "/", body: .formatted(.hiragana, "あ")).useJapaneseMarks)
    precondition(rules(raw: "kanji", suffix: "]", body: .selected("漢字", form: nil)).useJapaneseMarks)
    precondition(
        rules(raw: "a", automaticText: "あ", selected: "ア").spaceDecision(before: "!", editing: false) == .waitForEquals)
    precondition(
        rules(raw: "a", suffix: "!", automaticText: "あ", selected: "ア").spaceDecision(before: "=", editing: false)
            == .restore)
    precondition(
        rules(raw: "a", suffix: "!", body: .formatted(.katakana, "ア")).spaceDecision(before: "=", editing: false)
            == .keep)
    precondition(!rules(suffix: "-", context: .none).canSelectSymbol("-", plainSpace: true))
    precondition(rules(suffix: "-", context: .none).canSelectSymbol("-", plainSpace: false))
    precondition(!rules(suffix: "]", context: .checkbox).canSelectSymbol("]", plainSpace: false))
}
