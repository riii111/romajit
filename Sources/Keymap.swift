// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 and 2027-01-02 by Romajit contributors
import AppKit

extension InputKey {
    init(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let code = event.keyCode

        if flags == .control || flags == [.control, .shift] {
            let letter = event.charactersIgnoringModifiers?.lowercased()
            if letter == ";" || letter == ":" {
                self = .form(.latin)
                return
            }
            guard flags == .control else {
                self = .other
                return
            }

            switch letter {
            case "j": self = .form(.hiragana)
            case "k": self = .form(.katakana)
            case "l": self = .form(.wideLatin)
            case "h": self = .backspace
            case "n": self = .choose(.shortcut, step: 1)
            case "p": self = .choose(.shortcut, step: -1)
            case "b": self = .move(-1)
            case "f": self = .move(1)
            case "v": self = .page(1)
            case "r": self = .page(-1)
            default: self = code == 51 ? .escape : .other
            }
            return
        }

        guard flags.isEmpty || flags == .shift else {
            self = .other
            return
        }

        switch (flags, code) {
        case ([], 97): self = .form(.hiragana)
        case ([], 98): self = .form(.katakana)
        case (.shift, 100): self = .form(.halfKana)
        case ([], 101): self = .form(.wideLatin)
        case ([], 100), ([], 109): self = .form(.latin)
        case (_, 116), (_, 121): self = .page(code == 121 ? 1 : -1)
        case (_, 49): self = .choose(.space, step: flags == .shift ? -1 : 1)
        case (_, 125), (_, 126): self = .choose(.arrow, step: code == 126 ? -1 : 1)
        case (_, 123): self = .move(-1, openSelection: flags.isEmpty)
        case (_, 124): self = .move(1)
        case (_, 51): self = .backspace
        case (_, 53): self = .escape
        case (_, 36), (_, 76): self = .enter
        default:
            guard let text = event.characters, text.utf8.count == 1, let ch = text.first,
                let ascii = ch.asciiValue, (33...126).contains(ascii)
            else {
                self = .other
                return
            }
            self = ch.isNumber ? .digit : .character(ch)
        }
    }
}
