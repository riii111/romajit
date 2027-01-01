// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import AppKit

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
            rect.height > 0
        else {
            orderOut(nil)
            return
        }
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
        setFrame(
            NSRect(
                x: x, y: y >= bounds.minY ? y : min(rect.maxY + 3, bounds.maxY - height),
                width: width, height: height), display: true)
        orderFrontRegardless()
    }
}
