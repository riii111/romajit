// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 Romajit contributors

// InputMethodKit can call back synchronously, even for the same client.
final class InputSession {
    enum Delivery { case consumed, pass, interrupted }

    var state = InputState.idle
    private(set) var revision: UInt = 0

    func beginEvent() -> UInt {
        revision &+= 1
        return revision
    }

    func reset() {
        revision &+= 1
        state = .idle
    }

    func commit(_ text: String, next: InputState, passKey: Bool, insert: (String) -> Void,
                permitted: () -> Bool, mark: (String) -> Void) -> Delivery {
        let version = revision
        state = .idle
        guard permitted(), revision == version else { return .interrupted }
        insert(text)

        // A digit, Tab or the next marked character must not reach a different input field.
        guard revision == version, permitted(), revision == version else { return .interrupted }
        state = next
        if let composition = next.composition { mark(composition.text) }
        return passKey ? .pass : .consumed
    }
}
