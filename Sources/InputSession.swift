// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 Romajit contributors

// InputMethodKit can call back synchronously, even for the same client.
final class InputSession {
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

    func commitThenMark(_ previous: String, next: InputState, insert: (String) -> Void,
                        permitted: () -> Bool, mark: (String) -> Void) -> Bool {
        let version = revision
        state = .idle
        insert(previous)

        // Once the previous text is inserted, never forward this key to a different field.
        guard revision == version, permitted(), revision == version else { return true }
        state = next
        mark(next.composition?.text ?? "")
        return true
    }
}
