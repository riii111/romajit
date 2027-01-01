// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Foundation

struct Selection {
    private let clauses: [[String]]
    private var indices: [Int]
    private(set) var focus: Int
    let isSymbol: Bool

    init(beforeSymbol: String, options: [String], current: Character? = nil) {
        var choices = options
        if let current, !choices.contains(String(current)) { choices.insert(String(current), at: 0) }
        clauses = [[beforeSymbol], choices]
        indices = [0, current.flatMap { choices.firstIndex(of: String($0)) } ?? 0]
        focus = 1
        isSymbol = true
    }

    init?(_ raw: String, preview: String, adjusted: String? = nil, kanaPrefix: String? = nil) {
        let input = kanaPrefix.map { String(preview.dropFirst($0.count)) } ?? raw
        guard var parts = Engine.candidates(input, isReading: kanaPrefix != nil) else { return nil }
        if let kanaPrefix, !kanaPrefix.isEmpty { parts.insert([kanaPrefix], at: 0) }
        guard parts.allSatisfy({ !$0.isEmpty && !$0.contains("") }),
            parts.map({ $0[0] }).joined() == preview,
            let last = parts.lastIndex(where: { $0.count > 1 })
        else { return nil }
        if let adjusted {
            // A whole-word correction has no reliable mapping to individual clause boundaries.
            guard parts.count == 1, preview == raw else { return nil }
            parts[0] = [adjusted] + parts[0].dropFirst().filter { $0 != adjusted } + [raw]
        }
        clauses = parts
        indices = Array(repeating: 0, count: parts.count)
        focus = last
        isSymbol = false
    }

    var options: [String] { clauses[focus] }
    var choice: String { options[indices[focus]] }
    var text: String { clauses.indices.map { clauses[$0][indices[$0]] }.joined() }
    var range: NSRange {
        let start = (0..<focus).reduce(0) { $0 + clauses[$1][indices[$1]].utf16.count }
        return NSRange(location: start, length: choice.utf16.count)
    }

    mutating func cycle(_ step: Int) {
        indices[focus] = (indices[focus] + step + options.count) % options.count
    }

    mutating func move(_ step: Int) {
        var next = focus + step
        while clauses.indices.contains(next) {
            if clauses[next].count > 1 {
                focus = next
                break
            }
            next += step
        }
    }

    static let pageSize = 7

    mutating func page(_ direction: Int) {
        indices[focus] = min(options.count - 1, max(0, index + direction * Self.pageSize))
    }

    var index: Int { indices[focus] }
}
