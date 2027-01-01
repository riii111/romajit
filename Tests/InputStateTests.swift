// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 Romajit contributors
import AppKit

func checkInputState() {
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
