// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Foundation

struct EditTail: Decodable {
    struct Unit: Decodable {
        let length: Int
        let text: String
    }

    let prefix: String
    let japanese: Bool
    var units: [Unit]

    var reading: String { units.map(\.text).joined() }
}

enum Engine {
    static func open(_ path: String, userPath: String? = nil) -> Bool {
        let file = userPath ?? NSHomeDirectory() + "/Library/Application Support/Romajit/propernouns.txt"
        return offline_open(path, file) == 1
    }

    static func convert(_ raw: String) -> String {
        string(offline_read(raw)) ?? raw
    }

    static func preview(_ raw: String) -> String? {
        string(offline_preview(raw))
    }

    static func format(_ input: String, as form: Composition.Form, isReading: Bool) -> String? {
        string(offline_form(input, form.rawValue, isReading ? 1 : 0))
    }

    static func editTail(_ raw: String, adjusted: Bool) -> EditTail? {
        decode(offline_edit_tail(raw, adjusted ? 1 : 0))
    }

    static func candidates(_ input: String, isReading: Bool) -> [[String]]? {
        decode(isReading ? offline_kana_candidates(input) : offline_candidates(input))
    }

    static func isTerminalProse(_ line: String) -> Bool {
        offline_terminal_prose(line) == 1
    }

    private static func string(_ pointer: UnsafeMutablePointer<CChar>?) -> String? {
        guard let pointer else { return nil }
        defer { offline_free(pointer) }
        return String(cString: pointer)
    }

    private static func decode<T: Decodable>(_ pointer: UnsafeMutablePointer<CChar>?) -> T? {
        guard let pointer else { return nil }
        defer { offline_free(pointer) }
        return try? JSONDecoder().decode(T.self, from: Data(bytes: pointer, count: strlen(pointer)))
    }
}
