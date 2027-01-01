// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
import AppKit

struct Selection {
    private let clauses: [[String]]
    private var indices: [Int]
    private(set) var focus: Int

    init?(_ raw: String, preview: String, adjusted: String? = nil, kanaPrefix: String? = nil) {
        let candidates: UnsafeMutablePointer<CChar>?
        if let kanaPrefix {
            candidates = offline_kana_candidates(String(preview.dropFirst(kanaPrefix.count)))
        } else {
            candidates = offline_candidates(raw)
        }
        guard let pointer = candidates else { return nil }
        defer { offline_free(pointer) }
        let data = Data(bytes: pointer, count: strlen(pointer))
        guard var parts = try? JSONDecoder().decode([[String]].self, from: data) else { return nil }
        if let kanaPrefix, !kanaPrefix.isEmpty { parts.insert([kanaPrefix], at: 0) }
        guard parts.allSatisfy({ !$0.isEmpty && !$0.contains("") }),
              parts.map({ $0[0] }).joined() == preview,
              let last = parts.lastIndex(where: { $0.count > 1 }) else { return nil }
        if let adjusted {
            // A whole-word correction has no reliable mapping to individual clause boundaries.
            guard parts.count == 1, preview == raw else { return nil }
            parts[0] = [adjusted] + parts[0].dropFirst().filter { $0 != adjusted } + [raw]
        }
        clauses = parts
        indices = Array(repeating: 0, count: parts.count)
        focus = last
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

final class ChoicePanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .popUpMenu
        hasShadow = true
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
        isReleasedWhenClosed = false
    }

    func show(_ state: Selection, at rect: NSRect) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: rect.minX, y: rect.midY)) }),
              rect.height > 0 else { orderOut(nil); return }
        let bounds = screen.visibleFrame
        let first = state.index / Selection.pageSize * Selection.pageSize
        let rows = state.options[first...].prefix(Selection.pageSize).enumerated().map { offset, value in
            let row = NSTextField(labelWithString: "  " + value + "  ")
            row.font = .systemFont(ofSize: 16)
            if first + offset == state.index {
                row.drawsBackground = true
                row.backgroundColor = .selectedContentBackgroundColor
                row.textColor = .selectedMenuItemTextColor
            }
            return row
        }
        let width = min(bounds.width, max(112, rows.map { $0.intrinsicContentSize.width }.max() ?? 0) + 8)
        let height = CGFloat(rows.count * 26 + 8)
        let x = max(bounds.minX, min(rect.minX, bounds.maxX - width))
        let y = rect.minY - height - 3
        let view = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        for (i, row) in rows.enumerated() {
            row.frame = NSRect(x: 4, y: height - CGFloat((i + 1) * 26) - 4, width: width - 8, height: 24)
            view.addSubview(row)
        }
        contentView = view
        setFrame(NSRect(x: x, y: y >= bounds.minY ? y : min(rect.maxY + 3, bounds.maxY - height),
                        width: width, height: height), display: true)
        orderFrontRegardless()
    }
}
