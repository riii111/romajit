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
        let font = NSFont.systemFont(ofSize: 16)
        let selectedFont = NSFont.boldSystemFont(ofSize: 16)
        let rows = state.options[first...].prefix(Selection.pageSize).enumerated().map { offset, value in
            let row = NSTextField(labelWithString: "  " + value + "  ")
            row.font = font
            row.lineBreakMode = .byTruncatingTail
            if first + offset == state.index {
                row.font = selectedFont
                row.drawsBackground = true
                row.backgroundColor = .selectedContentBackgroundColor
                row.textColor = .selectedMenuItemTextColor
            }
            return row
        }
        let position = NSTextField(labelWithString: "\(state.index + 1) / \(state.options.count)")
        let positionFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        position.font = positionFont
        position.textColor = .secondaryLabelColor
        position.alignment = .right
        let measuringRow = NSTextField(labelWithString: "")
        measuringRow.font = selectedFont
        measuringRow.drawsBackground = true
        let candidateWidth =
            state.options.map { value in
                measuringRow.stringValue = "  " + value + "  "
                return measuringRow.intrinsicContentSize.width
            }.max() ?? 0
        let count = state.options.count
        let positionWidth = ("\(count) / \(count)" as NSString).size(withAttributes: [.font: positionFont]).width
        let width = min(bounds.width, max(112, candidateWidth, positionWidth) + 8)
        let height = CGFloat(rows.count * 26 + 28)
        // Reserve a full page for placement so the final page opens on the same side.
        let placementHeight = CGFloat(min(state.options.count, Selection.pageSize) * 26 + 28)
        let x = max(bounds.minX, min(rect.minX, bounds.maxX - width))
        let y = rect.minY - height - 3
        let view = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        for (i, row) in rows.enumerated() {
            row.frame = NSRect(x: 4, y: height - CGFloat((i + 1) * 26) - 4, width: width - 8, height: 24)
            view.addSubview(row)
        }
        position.frame = NSRect(x: 4, y: 4, width: width - 8, height: 16)
        view.addSubview(position)
        contentView = view
        setFrame(
            NSRect(
                x: x, y: rect.minY - placementHeight - 3 >= bounds.minY ? y : min(rect.maxY + 3, bounds.maxY - height),
                width: width, height: height), display: true)
        orderFrontRegardless()
    }
}
