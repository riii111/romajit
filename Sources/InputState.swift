// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 and 2027-01-02 by Romajit contributors

enum InputKey {
    enum CandidateKey { case space, arrow, shortcut }

    case character(Character)
    case digit
    case form(Composition.Form)
    case choose(CandidateKey, step: Int)
    case move(Int, openSelection: Bool = false)
    case page(Int)
    case backspace
    case escape
    case enter
    case other
}

enum InputEffect: Equatable {
    case pass
    case consume
    case mark
    case present
    case commit(String, passKey: Bool)
    case waitForRelease
}

enum InputState {
    case idle
    case following(Composition.Continuation, afterDigit: Bool)
    case composing(Composition)

    var composition: Composition? {
        guard case .composing(let value) = self else { return nil }
        return value
    }

    private var editable: Composition {
        switch self {
        case .idle: return Composition()
        case .following(let context, let digit): return Composition(afterDigit: digit, context: context)
        case .composing(let value): return value
        }
    }

    typealias Transition = (state: InputState, effect: InputEffect)

    func reduce(_ key: InputKey) -> Transition {
        var value = editable
        let afterOperandSpace = value.pendingOperandSpace
        value.pendingOperandSpace = false

        func finish(_ next: InputState = .idle, passKey: Bool = true) -> Transition {
            (next, value.isEmpty ? .pass : .commit(value.text, passKey: passKey))
        }

        switch key {
        case .character(let ch):
            let completed = value.append(ch, afterOperandSpace: afterOperandSpace)
            return (.composing(value), completed.map { .commit($0, passKey: false) } ?? .mark)

        case .digit:
            value.prepareForDigit()
            return finish(.following(value.afterNumber, afterDigit: true))

        case .form(let form):
            guard !value.isEmpty else { return (.idle, .pass) }
            // A control character must not submit a partially composed prompt.
            guard value.apply(form) else { return (self, .consume) }
            return (.composing(value), .mark)

        case .choose(let source, let step):
            guard !value.isEmpty else {
                return source == .space ? (.following(value.afterSpace, afterDigit: false), .pass) : (.idle, .pass)
            }
            let opening = value.selection == nil
            if opening && !value.startSelection(space: source == .space, reverse: step < 0) {
                guard source == .space else { return finish() }
                return finish(.following(value.afterSpace, afterDigit: false))
            }
            if !opening || source != .arrow { value.selection?.cycle(step) }
            value.pendingOperandSpace = opening && source == .space && step == 1 && !value.hasSuffix
            return (.composing(value), .present)

        case .move(let step, let openSelection):
            var moved = value
            if moved.selection == nil {
                guard openSelection, moved.startSelection(space: false), moved.text == value.text else {
                    return finish()
                }
            }
            let from = moved.selection?.focus
            moved.selection?.move(step)
            guard value.selection != nil || moved.selection?.focus != from else { return finish() }
            return (.composing(moved), .present)

        case .page(let direction):
            guard value.selection != nil else { return finish() }
            value.selection?.page(direction)
            return (.composing(value), .present)

        case .backspace, .escape:
            guard !value.isEmpty else { return (.idle, .pass) }
            if case .escape = key {
                guard value.selection != nil else { return (.idle, .mark) }
                value.selection = nil
            } else if let selection = value.selection, selection.isSymbol || !value.hasSuffix {
                value.selection = nil
            } else {
                value.backspace()
            }
            return (value.isEmpty ? .idle : .composing(value), .mark)

        case .enter:
            if value.hasSuffix { return (self, .waitForRelease) }
            return finish(passKey: false)

        case .other:
            return finish()
        }
    }
}
