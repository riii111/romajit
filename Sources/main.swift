// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Carbon
import InputMethodKit

func convert(_ raw: String) -> String {
    guard let output = offline_read(raw) else { return raw }
    defer { offline_free(output) }
    return String(cString: output)
}

@objc(RomajitInputController)
final class RomajitInputController: IMKInputController {
    private weak var owner: AnyObject?
    private weak var continuationClient: AnyObject?
    private var continuation = Composition.Continuation.none
    private var digit = false

    private static let terminals: Set<String> = [
        "com.superlogical.rex", "com.apple.Terminal", "com.googlecode.iterm2", "com.github.wez.wezterm",
        "org.alacritty", "com.mitchellh.ghostty", "net.kovidgoyal.kitty", "dev.warp.Warp-Stable"
    ]

    private func terminalProse(_ client: IMKTextInput) -> Bool {
        let cursor = client.selectedRange()
        guard cursor.location != NSNotFound, cursor.location > 0, cursor.length == 0 else { return false }
        let count = min(cursor.location, 256)
        let range = NSRange(location: cursor.location - count, length: count)
        guard let value = client.attributedSubstring(from: range)?.string, value.utf16.count == count else { return false }
        let line = value.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline }).last ?? ""
        // A partial command could look like a chat prompt.
        guard line.utf16.count < count || count == cursor.location else { return false }
        return offline_terminal_prose(String(line)) == 1
    }

    private func follow(_ sender: Any!, _ next: Composition.Continuation, number: Bool = false) {
        commitComposition(sender)
        if owner == nil {
            continuationClient = sender as AnyObject
            continuation = next
            digit = number
        }
    }
    private var composition = Composition()
    private var confirmation: (timer: Timer, range: NSRange)?
    private var panel: ChoicePanel?
    private var panelWatch: Timer?
    private let current = NSRange(location: NSNotFound, length: 0)

    private func allowed(_ client: IMKTextInput) -> Bool {
        guard !IsSecureEventInputEnabled(), let app = client.bundleIdentifier(),
              !app.isEmpty, app != "com.apple.loginwindow", app != "com.apple.SecurityAgent",
              let front = NSWorkspace.shared.frontmostApplication,
              app == front.bundleIdentifier else { return false }
        // Never request Accessibility privileges. Use the upstream check when already trusted.
        return !AXIsProcessTrusted() || Self.focusedFieldIsSecure(front.processIdentifier) == false
    }

    private static func focusedFieldIsSecure(_ pid: pid_t) -> Bool? {
        let application = AXUIElementCreateApplication(pid)
        // 応答しないアプリからの取得で打鍵を長く止めない。
        AXUIElementSetMessagingTimeout(application, 0.02)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let field = value as! AXUIElement
        AXUIElementSetMessagingTimeout(field, 0.02)
        var subrole: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &subrole)
        if result == .success, let name = subrole as? String {
            return name == kAXSecureTextFieldSubrole
        }
        guard result == .noValue || result == .attributeUnsupported else { return nil }
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(field, kAXRoleAttribute as CFString, &role) == .success,
              let role = role as? String else { return nil }
        return [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) ? false : nil
    }

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask.keyDown.rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let client = sender as? IMKTextInput, allowed(client) else {
            reset()
            return false
        }
        guard event.type == .keyDown else { return false }
        let same = continuationClient === sender as AnyObject
        let afterDigit = same && digit
        let context: Composition.Continuation = same ? continuation : .none
        continuationClient = nil
        if owner !== sender as AnyObject { reset() }
        if let pending = confirmation {
            if event.keyCode == 36 || event.keyCode == 76 { return true }
            finishConfirmation(pending.timer)
            guard allowed(client) else { return false }
        }
        owner = sender as AnyObject
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let control = modifiers == .control || modifiers == [.control, .shift]
        let letter = control ? event.charactersIgnoringModifiers?.lowercased() : nil
        var code = event.keyCode
        if !composition.isEmpty {
            let form: Composition.Form?
            switch (modifiers, letter, code) {
            case (.control, "j", _), ([], _, 97): form = .hiragana
            case (.control, "k", _), ([], _, 98): form = .katakana
            case (.shift, _, 100): form = .halfKana
            case (.control, "l", _), ([], _, 101): form = .wideLatin
            case (.control, ";", _), (.control, ":", _), ([.control, .shift], ":", _), ([.control, .shift], ";", _),
                 ([], _, 100), ([], _, 109): form = .latin
            default: form = nil
            }
            if let form {
                if composition.apply(form) {
                    dismiss()
                    return mark(client)
                }
                // A control character must not submit a partially composed prompt.
                return true
            }
        }
        if modifiers == .control && !composition.isEmpty {
            switch letter {
            case "h": code = 51
            case "n": code = 125
            case "p": code = 126
            case "b" where composition.selection != nil: code = 123
            case "f" where composition.selection != nil: code = 124
            case "v" where composition.selection != nil: code = 121
            case "r" where composition.selection != nil: code = 116
            default:
                guard code == 51 else { commitComposition(sender); return false }
                code = 53
            }
        } else if !modifiers.intersection([.command, .control, .option]).isEmpty {
            commitComposition(sender)
            return false
        }
        switch code {
        case 116, 121:
            guard composition.selection != nil else { commitComposition(sender); return false }
            composition.selection?.page(code == 121 ? 1 : -1)
            return present(client)
        case 49, 125, 126:
            guard !composition.isEmpty else { return false }
            let opening = composition.selection == nil
            if opening && !composition.startSelection(space: code == 49) {
                follow(sender, code == 49 ? composition.afterSpace : .none)
                return false
            }
            if code == 49 || !opening || control {
                let backwards = code == 126 || (code == 49 && event.modifierFlags.contains(.shift))
                composition.selection?.cycle(backwards ? -1 : 1)
            }
            return present(client)
        case 123, 124:
            guard composition.selection != nil else {
                commitComposition(sender)
                return false
            }
            composition.selection?.move(code == 123 ? -1 : 1)
            return present(client)
        case 51, 53:
            guard !composition.isEmpty else { return false }
            if composition.selection != nil && (!composition.hasSuffix || code == 53) {
                composition.selection = nil
                dismiss()
            } else if code == 53 {
                reset()
            } else {
                composition.backspace()
            }
        case 36, 76:
            guard !composition.isEmpty else { return false }
            // Chrome can deliver repeats directly to the page once marked text disappears.
            let code = event.keyCode
            guard composition.hasSuffix, CGEventSource.keyState(.combinedSessionState, key: code) else {
                commitComposition(sender)
                return true
            }
            let marked = client.markedRange()
            guard owner === sender as AnyObject, !composition.isEmpty else { return true }
            guard marked.location != NSNotFound, marked.length == composition.text.utf16.count else {
                commitComposition(sender)
                return true
            }
            let timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                guard !IsSecureEventInputEnabled(), self.owner != nil else { self.reset(); return }
                if !CGEventSource.keyState(.combinedSessionState, key: code) {
                    self.finishConfirmation(timer)
                }
            }
            confirmation = (timer, marked)
            return true
        default:
            guard let text = event.characters, text.utf8.count == 1,
                  let ch = text.first, let ascii = ch.asciiValue, (33...126).contains(ascii) else {
                commitComposition(sender)
                return false
            }
            if ch.isNumber {
                composition.prepareForDigit()
                follow(sender, composition.isEmpty ? context : composition.afterNumber, number: true)
                return false
            }
            if composition.isEmpty {
                if let app = client.bundleIdentifier(), Self.terminals.contains(app) {
                    guard terminalProse(client), owner === sender as AnyObject, allowed(client) else { return false }
                }
                composition = Composition(afterDigit: afterDigit, context: context)
            }
            dismiss()
            if let previous = composition.append(ch) {
                let next = composition
                composition = Composition()
                client.insertText(NSAttributedString(string: previous), replacementRange: current)
                guard owner === sender as AnyObject, composition.isEmpty, allowed(client) else { return false }
                composition = next
            }
        }
        return mark(client)
    }

    private func mark(_ client: IMKTextInput) -> Bool {
        let shown = composition.text
        client.setMarkedText(NSAttributedString(string: shown), selectionRange: NSRange(location: shown.utf16.count, length: 0), replacementRange: current)
        return true
    }

    private func finishConfirmation(_ timer: Timer) {
        timer.invalidate()
        guard let pending = confirmation, pending.timer === timer,
              let client = owner as? IMKTextInput, allowed(client),
              client.markedRange() == pending.range else { reset(); return }
        guard confirmation?.timer === timer else { return }
        commitComposition(client)
    }

    private func present(_ client: IMKTextInput) -> Bool {
        guard let state = composition.selection, allowed(client) else { reset(); return false }
        let range = composition.range
        let marked = NSMutableAttributedString(string: composition.text)
        marked.addAttribute(.underlineStyle, value: NSUnderlineStyle.thick.rawValue, range: range)
        client.setMarkedText(marked, selectionRange: range, replacementRange: current)
        // Marking text can synchronously end the session or change the active client.
        guard composition.selection != nil, owner === client as AnyObject, allowed(client) else { reset(); return true }
        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: range.location, lineHeightRectangle: &rect)
        guard composition.selection != nil, owner === client as AnyObject, allowed(client) else { reset(); return true }
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { reset(); return true }
        if panel == nil { panel = ChoicePanel() }
        panel?.show(state, at: rect)
        panelWatch?.invalidate()
        panelWatch = nil
        // A focus change can enable secure input without sending another key to the IME.
        if panel?.isVisible == true {
            panelWatch = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                if IsSecureEventInputEnabled() || self.owner == nil
                    || NSWorkspace.shared.frontmostApplication?.processIdentifier != pid
                    || self.panel?.isOnActiveSpace != true
                    || (AXIsProcessTrusted() && Self.focusedFieldIsSecure(pid) != false) {
                    self.reset()
                }
            }
        }
        return true
    }

    private func dismiss() {
        panelWatch?.invalidate()
        panelWatch = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func reset() {
        dismiss()
        owner = nil
        continuationClient = nil
        continuation = .none
        digit = false
        confirmation?.timer.invalidate()
        confirmation = nil
        composition = Composition()
    }

    override func commitComposition(_ sender: Any!) {
        let text = owner === sender as AnyObject ? composition.text : ""
        reset()
        guard !text.isEmpty, let client = sender as? IMKTextInput, allowed(client) else { return }
        client.insertText(NSAttributedString(string: text), replacementRange: current)
    }

    override func activateServer(_ sender: Any!) {
        reset()
        super.activateServer(sender)
    }

    override func deactivateServer(_ sender: Any!) {
        reset()
        super.deactivateServer(sender)
    }
}

guard let path = Bundle.main.resourcePath, offline_open(path) == 1 else { exit(1) }
if CommandLine.arguments.contains("--check") {
    checkComposition()
    checkCandidates()
    checkMixedText()
    exit(0)
}
guard let id = Bundle.main.bundleIdentifier,
      let server = IMKServer(name: id + "_Connection", bundleIdentifier: id) else { exit(1) }
withExtendedLifetime(server) { NSApplication.shared.run() }
