import AppKit

func checkInputState() {
    checkSymbolRules()
    checkSymbols()
    let space = InputKey.choose(.space, step: 1)
    let down = InputKey.choose(.arrow, step: 1)
    func typed(_ text: String, from start: InputState = .idle) -> InputState {
        text.reduce(start) { state, ch in
            state.reduce(ch.isNumber ? .digit : ch == " " ? space : .character(ch)).state
        }
    }

    let partial = typed("nyuuryo")
    let confirmed = partial.reduce(.enter)
    precondition(confirmed.effect == .commit("入りょ", passKey: false))
    precondition(confirmed.state.reduce(.enter).effect == .pass)
    precondition(typed("ku", from: partial).composition?.text == "入力")

    for keys in ["CodexdePRworebyuusuru", "CodexdePRworebyu-suru"] {
        let review = typed(keys)
        precondition(review.composition?.text == "CodexでPRをレビューする")
        precondition(review.reduce(.enter).effect == .commit("CodexでPRをレビューする", passKey: false))
    }

    let punctuation = typed("kyouha.")
    let held = punctuation.reduce(.enter)
    precondition(held.effect == .waitForRelease && held.state.composition?.text == "今日は。")
    precondition(held.state.reduce(.enter).effect == .waitForRelease)
    let boundary = punctuation.reduce(.character("k"))
    precondition(boundary.effect == .commit("今日は。", passKey: false))
    precondition(boundary.state.composition?.text == "k")
    precondition(typed("[]").reduce(.form(.hiragana)).state.composition?.text == "「」")

    let word = typed("utta")
    let opened = word.reduce(down)
    precondition(opened.effect == .present && opened.state.composition?.text == "売った")
    let choice = word.reduce(space)
    precondition(choice.effect == .present && choice.state.composition?.text == "打った")
    precondition(choice.state.reduce(.enter).effect == .commit("打った", passKey: false))
    let cancelled = choice.state.reduce(.escape)
    precondition(cancelled.effect == .mark && cancelled.state.composition?.text == "売った")
    precondition(cancelled.state.reduce(.escape).state.composition == nil)
    precondition(word.reduce(.backspace).state.composition?.text == "うっ")

    let mixed = typed("kyouhaharnexusnokanji").reduce(down).state
    let previous = mixed.reduce(.move(-1)).state.reduce(.move(-1))
    precondition(previous.effect == .present && previous.state.composition?.selection?.choice == "今日は")
    precondition(typed("hello").reduce(space).effect == .commit("hello", passKey: true))
    precondition(typed("kyouha").reduce(.other).effect == .commit("今日は", passKey: true))

    let number = typed("array[").reduce(.digit)
    precondition(number.effect == .commit("array[", passKey: true))
    let closing = number.state.reduce(.character("]"))
    precondition(closing.effect == .mark && closing.state.composition?.text == "]")
    let opening = typed("- ").reduce(.character("["))
    precondition(opening.effect == .mark && opening.state.composition?.text == "[")
    let checked = typed("- [ ").reduce(.character("]"))
    precondition(checked.effect == .mark && checked.state.composition?.text == "]")
    precondition(typed("`abc 123kyouha").composition?.text == "kyouha")
    precondition(typed("3.").composition?.text == ".")
    precondition(typed("3 ").reduce(.character(".")).state.composition?.text == "。")
}

private func checkSymbols() {
    let space = InputKey.choose(.space, step: 1)
    let reverse = InputKey.choose(.space, step: -1)
    let down = InputKey.choose(.arrow, step: 1)

    func type(_ keys: String) -> (String, InputState) {
        var state = InputState.idle
        var inserted = ""
        for key in keys {
            let step = state.reduce(key == " " ? space : key.isNumber ? .digit : .character(key))
            let pass: Bool
            switch step.effect {
            case .commit(let prior, let passKey):
                inserted += prior
                pass = passKey
            case .pass: pass = true
            default: pass = false
            }
            if pass { inserted.append(key) }
            state = step.state
        }
        return (inserted, state)
    }

    for key in "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~" {
        let state = InputState.idle.reduce(.character(key)).state
        let opened = state.reduce(down)
        guard opened.effect == .present, let marked = opened.state.composition,
            let choices = marked.selection?.options
        else { preconditionFailure(String(key)) }
        precondition(choices.first == state.composition?.text && choices.contains(String(key)))
        precondition(choices.count >= 2 && Set(choices).count == choices.count)
        var current = opened.state
        for option in choices {
            precondition(current.composition?.text == option)
            precondition(current.composition?.range == NSRange(location: 0, length: 1))
            precondition(current.reduce(.enter).effect == .waitForRelease)
            let next = current.reduce(space)
            precondition(next.effect == .present && next.state.reduce(reverse).state.composition?.text == option)
            current = next.state
        }
        precondition(current.composition?.text == choices.first)
        let structural = "-+*#>|`".contains(key)
        let first = state.reduce(structural ? reverse : space)
        precondition(first.effect == .present)
        for start in [state, first.state] {
            let half = start.reduce(.form(.latin))
            precondition(half.effect == .mark && half.state.composition?.text == String(key))
            precondition(half.state.composition?.selection == nil)
            let wide = half.state.reduce(.form(.wideLatin)).state
            precondition(wide.composition?.text.unicodeScalars.first?.value == UInt32(key.asciiValue!) + 0xFEE0)
            let japanese = wide.reduce(.form(.hiragana)).state
            precondition(
                japanese.composition?.text == (choices[0] == String(key) ? wide.composition?.text : choices[0]))
            precondition(japanese.reduce(.form(.katakana)).state.composition?.text == japanese.composition?.text)
            precondition(japanese.reduce(.enter).effect == .waitForRelease)
            precondition(japanese.reduce(.backspace).state.composition == nil)
        }
        if structural { precondition(state.reduce(space).effect == .commit(String(key), passKey: true)) }
        for cancel in [InputKey.escape, .backspace] {
            let restored = first.state.reduce(cancel)
            precondition(
                restored.state.composition?.selection == nil && restored.state.composition?.text == choices.first)
            precondition(restored.state.reduce(.backspace).state.composition == nil)
        }
    }

    for (key, initial, next, half) in [
        ("/", "・", "／", "/"), (".", "。", "．", "."),
        (",", "、", "，", ","), ("[", "「", "【", "["), ("]", "」", "】", "]"),
    ] {
        let state = type(key).1
        precondition(state.composition?.text == initial)
        let picked = state.reduce(space).state
        precondition(picked.composition?.text == next && picked.reduce(space).state.composition?.text == half)
        precondition(picked.reduce(.character("k")).effect == .commit(next, passKey: false))
        precondition(picked.reduce(.digit).effect == .commit(next, passKey: true))
    }

    let tail = type("kyouha/").1.reduce(space)
    precondition(tail.effect == .present && tail.state.composition?.text == "今日は／")
    precondition(tail.state.composition?.range == NSRange(location: 3, length: 1))
    let bracket = type("[kanji ]").1.reduce(space)
    precondition(bracket.state.composition?.text == "「漢字】")
    precondition(bracket.state.composition?.range == NSRange(location: 3, length: 1))

    let half = bracket.state.reduce(.form(.latin)).state
    precondition(half.composition?.text == "「漢字]")
    precondition(half.reduce(.backspace).state.composition?.text == "「漢字")
    precondition(half.reduce(.character("a")).effect == .commit("「漢字]", passKey: false))
    precondition(half.reduce(.digit).effect == .commit("「漢字]", passKey: true))
    let restored = half.reduce(.form(.hiragana)).state
    precondition(restored.composition?.text == "「漢字」")
    precondition(restored.reduce(space).state.composition?.text == "「漢字】")
    let mixed = type("kyouha.,").1.reduce(.form(.latin)).state
    precondition(mixed.composition?.text == "今日は。,")
    precondition(mixed.reduce(space).effect == .commit("今日は。,", passKey: true))
    precondition(mixed.reduce(.form(.hiragana)).state.composition?.text == "今日は。、")

    let explicit = type("a/").1.reduce(.form(.hiragana)).state
    precondition(explicit.composition?.text == "a・")
    precondition(explicit.reduce(space).state.composition?.text == "a／")
    for (key, mark) in zip("/,.[]", "･､｡｢｣") {
        let kana = type(String(key)).1.reduce(.form(.halfKana)).state
        precondition(kana.composition?.text == String(mark))
        let menu = kana.reduce(down)
        precondition(menu.state.composition?.selection?.choice == String(mark))
        precondition(menu.state.reduce(.escape).state.composition?.text == String(mark))
    }

    let operand = type("a ").1
    precondition(operand.composition?.text == "ア")
    let division = operand.reduce(.character("/"))
    precondition(division.effect == .mark && division.state.composition?.text == "a /")
    precondition(division.state.reduce(space).effect == .commit("a /", passKey: true))
    precondition(division.state.reduce(.backspace).state.composition?.text == "a ")
    for edited in [
        operand.reduce(space), operand.reduce(.page(1)), operand.reduce(.move(-1)),
        type("a").1.reduce(down), type("a").1.reduce(reverse), type("a").1.reduce(.choose(.shortcut, step: 1)),
    ] {
        let before = edited.state.composition!.text
        let after = edited.state.reduce(.character("/")).state.composition?.text
        precondition(after == before + "・" || after == before + "/")
    }
    precondition(type("kanji /").1.composition?.text == "漢字・")
    precondition(type("a ,").1.composition?.text == "ア、")
    let exclamation = type("a !").1
    precondition(exclamation.composition?.text == "ア！")
    let inequality = exclamation.reduce(.character("="))
    precondition(inequality.effect == .mark && inequality.state.composition?.text == "a !=")
    let chosen = exclamation.reduce(space).state
    let chosenText = chosen.composition!.text
    let afterChoice = chosen.reduce(.character("="))
    precondition(afterChoice.effect == .commit(chosenText, passKey: false))
    precondition(afterChoice.state.composition?.text == "=")

    for keys in [
        "a / b", "i - e", "e + o", "u * o", "i % j", "a == b", "a != b", "a >= b", "a && b", "a / b / c",
        "hello!", "Ktor/", "hello / world", "x / y", "foo[0]", "a/b", "a[0]", "x != y", "1 / 2",
        "x = a / b", "3 ./kanji", "a(b)", "https://example.com/a1kanji", "https://example.com/a?b=2",
        "https://example.com/", "http://localhost:8080/kanji",
        "/tmp/kanji", "/Users/test", "/help", "/1", "./src/main.swift", "../", "~/tmp", "1/2",
        "src/kanji", "//", "/*", "`x / y`", "`a 1 / kanji`", "- [ ]", "# ", "> ", "git /",
    ] {
        let (committed, state) = type(keys)
        let remaining = state.composition?.text ?? ""
        precondition(committed + remaining == keys, keys + " -> " + committed + remaining)
        let end = state.reduce(space).effect
        precondition(end == (remaining.isEmpty ? .pass : .commit(remaining, passKey: true)), keys)
    }
}

func checkKeymap() {
    func key(_ code: UInt16, _ chars: String, _ flags: NSEvent.ModifierFlags, _ bare: String? = nil) -> InputKey {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
            windowNumber: 0, context: nil, characters: chars,
            charactersIgnoringModifiers: bare ?? chars, isARepeat: false, keyCode: code)!
        return InputKey(event)
    }

    let word = "sakujo".reduce(InputState.idle) { $0.reduce(.character($1)).state }
    let left = key(123, "", [])
    precondition(word.reduce(left).effect == .commit("削除", passKey: true))
    let clauses = "kanjiAPIkanji".reduce(InputState.idle) { $0.reduce(.character($1)).state }
    let previous = clauses.reduce(left)
    precondition(previous.effect == .present && previous.state.composition?.text == "感じAPI感じ")
    precondition(previous.state.composition?.range == NSRange(location: 0, length: 2))
    precondition(previous.state.reduce(left).effect == .present)
    let cancelled = previous.state.reduce(.escape)
    precondition(cancelled.effect == .mark && cancelled.state.composition?.text == "感じAPI感じ")
    precondition(cancelled.state.composition?.selection == nil)
    for shortcut in [key(123, "", .shift), key(124, "", []), key(11, "b", .control)] {
        precondition(clauses.reduce(shortcut).effect == .commit("感じAPI感じ", passKey: true))
    }

    let symbolKeys: [(InputKey, String)] = [
        (key(41, ";", .control), ","), (key(39, ":", .control), ","), (key(41, ":", [.control, .shift], ";"), ","),
        (key(38, "\u{a}", .control, "j"), "、"), (key(40, "\u{b}", .control, "k"), "、"),
        (key(37, "\u{c}", .control, "l"), "，"), (key(100, "", .shift), "､"),
        (key(97, "", []), "、"), (key(98, "", []), "、"), (key(100, "", []), ","),
        (key(101, "", []), "，"), (key(109, "", []), ","),
    ]
    var sentence = word.reduce(.character(",")).state.reduce(.choose(.space, step: 1)).state
    for (shortcut, mark) in symbolKeys {
        let result = sentence.reduce(shortcut)
        precondition(result.effect == .mark && result.state.composition?.text == "削除" + mark)
        precondition(result.state.composition?.selection == nil)
        sentence = result.state
    }

    let shortcuts: [(InputKey, String)] = [
        (key(38, "\u{a}", .control, "j"), "さくじょ"),
        (key(40, "\u{b}", .control, "k"), "サクジョ"),
        (key(37, "\u{c}", .control, "l"), "ｓａｋｕｊｏ"),
        (key(41, ";", .control), "sakujo"),
        (key(41, ":", [.control, .shift], ";"), "sakujo"),
        (key(4, "\u{8}", .control, "h"), "さく"),
        (key(97, "", []), "さくじょ"),
        (key(98, "", []), "サクジョ"),
        (key(100, "", []), "sakujo"),
        (key(100, "", .shift), "ｻｸｼﾞｮ"),
        (key(101, "", []), "ｓａｋｕｊｏ"),
        (key(109, "", []), "sakujo"),
    ]
    for (shortcut, expected) in shortcuts {
        precondition(InputState.idle.reduce(shortcut).effect == .pass)
        let result = word.reduce(shortcut)
        precondition(result.effect == .mark && result.state.composition?.text == expected)
    }

    for code: UInt16 in [36, 76] {
        let enter = key(code, "\r", [])
        precondition(word.reduce(enter).effect == .commit("削除", passKey: false))
        precondition(word.reduce(.character(".")).state.reduce(enter).effect == .waitForRelease)
    }
}

func checkReentrantCommit() {
    enum Callback { case uninterrupted, changedField, nestedKey, secure, changedDuringCheck }
    let word = "kyouha".reduce(InputState.idle) { $0.reduce(.character($1)).state }
    let punctuation = word.reduce(.character(".")).state

    for (before, key) in [(punctuation, InputKey.character("k")), (word, .digit), (word, .other), (word, .enter)] {
        let step = before.reduce(key)
        guard case .commit(let previous, let passKey) = step.effect else { preconditionFailure() }

        for callback in [Callback.uninterrupted, .changedField, .nestedKey, .secure, .changedDuringCheck] {
            let session = InputSession()
            session.state = before
            var inserted = ""
            var marked = ""
            let delivery = session.commit(
                previous, next: step.state, passKey: passKey,
                insert: { text in
                    precondition(session.state.composition == nil)
                    inserted += text
                    if callback == .changedField { session.reset() }
                    if callback == .nestedKey {
                        _ = session.beginEvent()
                        session.state = session.state.reduce(.character("x")).state
                    }
                },
                permitted: {
                    if inserted.isEmpty { return true }
                    if callback == .changedDuringCheck { session.reset() }
                    return callback != .secure
                }, mark: { marked += $0 })

            precondition(inserted == before.composition?.text)
            switch callback {
            case .uninterrupted:
                precondition(delivery == (passKey ? .pass : .consumed))
                precondition(marked == (step.state.composition?.text ?? ""))
            case .nestedKey:
                precondition(delivery == .interrupted && marked.isEmpty && session.state.composition?.text == "x")
            case .changedField, .secure, .changedDuringCheck:
                guard case .idle = session.state else { preconditionFailure() }
                precondition(delivery == .interrupted && marked.isEmpty)
            }
        }
    }
}
