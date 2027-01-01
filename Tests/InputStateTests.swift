// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 Romajit contributors
import AppKit

func checkInputState() {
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

    let punctuation = typed("kyouha.")
    let held = punctuation.reduce(.enter)
    precondition(held.effect == .waitForRelease && held.state.composition?.text == "今日は。")
    precondition(held.state.reduce(.enter).effect == .waitForRelease)
    let boundary = punctuation.reduce(.character("k"))
    precondition(boundary.effect == .commit("今日は。", passKey: false))
    precondition(boundary.state.composition?.text == "k")
    precondition(typed("[]").reduce(.form(.hiragana)).effect == .consume)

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
    precondition(typed("]", from: number.state).composition?.text == "]")
    precondition(typed("- [ ]").composition?.text == "]")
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
              let choices = marked.selection?.options else { preconditionFailure(String(key)) }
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
        if structural { precondition(state.reduce(space).effect == .commit(String(key), passKey: true)) }
        for cancel in [InputKey.escape, .backspace] {
            let restored = first.state.reduce(cancel)
            precondition(restored.state.composition?.selection == nil && restored.state.composition?.text == choices.first)
            precondition(restored.state.reduce(.backspace).state.composition == nil)
        }
    }

    for (key, initial, next, half) in [("/", "・", "／", "/"), (".", "。", "．", "."),
                                       (",", "、", "，", ","), ("[", "「", "【", "["), ("]", "」", "】", "]")] {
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

    for keys in ["hello!", "Ktor/", "hello / world", "x / y", "foo[0]", "a/b", "a[0]", "x != y", "1 / 2",
                 "x = a / b", "3 ./kanji", "a(b)", "https://example.com/a1kanji", "https://example.com/a?b=2",
                 "https://example.com/", "http://localhost:8080/kanji",
                 "/tmp/kanji", "/Users/test", "/help", "/1", "./src/main.swift", "../", "~/tmp", "1/2",
                 "src/kanji", "//", "/*", "`x / y`", "`a 1 / kanji`", "- [ ]", "# ", "> ", "git /"] {
        let (committed, state) = type(keys)
        let remaining = state.composition?.text ?? ""
        precondition(committed + remaining == keys, keys + " -> " + committed + remaining)
        let end = state.reduce(space).effect
        precondition(end == (remaining.isEmpty ? .pass : .commit(remaining, passKey: true)), keys)
    }
}

func checkKeymap() {
    func key(_ code: UInt16, _ chars: String, _ flags: NSEvent.ModifierFlags, _ bare: String? = nil) -> InputKey {
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                    windowNumber: 0, context: nil, characters: chars,
                                    charactersIgnoringModifiers: bare ?? chars, isARepeat: false, keyCode: code)!
        return InputKey(event)
    }

    let word = "sakujo".reduce(InputState.idle) { $0.reduce(.character($1)).state }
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
        (key(109, "", []), "sakujo")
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
            let delivery = session.commit(previous, next: step.state, passKey: passKey, insert: { text in
                precondition(session.state.composition == nil)
                inserted += text
                if callback == .changedField { session.reset() }
                if callback == .nestedKey {
                    _ = session.beginEvent()
                    session.state = session.state.reduce(.character("x")).state
                }
            }, permitted: {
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
