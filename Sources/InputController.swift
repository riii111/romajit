// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Carbon
import InputMethodKit

@objc(RomajitInputController)
final class RomajitInputController: IMKInputController {
    private weak var owner: AnyObject?
    private let session = InputSession()
    private var confirmation: (timer: Timer, range: NSRange)?
    private var panel: ChoicePanel?
    private var panelWatch: Timer?
    private let current = NSRange(location: NSNotFound, length: 0)

    private static let terminals: Set<String> = [
        "com.superlogical.rex", "com.apple.Terminal", "com.googlecode.iterm2", "com.github.wez.wezterm",
        "org.alacritty", "com.mitchellh.ghostty", "net.kovidgoyal.kitty", "dev.warp.Warp-Stable",
    ]

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask.keyDown.rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let client = sender as? IMKTextInput else {
            reset()
            return false
        }
        guard stillAllowed(client, at: session.revision) else { return false }
        guard event.type == .keyDown else { return false }
        if owner !== sender as AnyObject { reset() }

        if let pending = confirmation {
            if event.keyCode == 36 || event.keyCode == 76 { return true }
            guard finishConfirmation(pending.timer) else { return true }
        }

        owner = sender as AnyObject
        let version = session.beginEvent()
        let key = InputKey(event)
        if case .character = key, session.state.composition == nil,
            let app = client.bundleIdentifier(), Self.terminals.contains(app)
        {
            guard terminalProse(client), allowed(client), version == session.revision else {
                if version == session.revision { reset() }
                return false
            }
        }

        guard version == session.revision else { return false }
        return apply(session.state.reduce(key), to: client, code: event.keyCode)
    }

    private func apply(_ step: InputState.Transition, to client: IMKTextInput, code: UInt16) -> Bool {
        switch step.effect {
        case .pass:
            session.state = step.state
            return false
        case .consume:
            return true
        case .mark:
            dismiss()
            session.state = step.state
            mark(step.state.composition?.text ?? "", in: client)
            return true
        case .present:
            session.state = step.state
            return present(client)
        case .commit(let text, let passKey):
            return commit(text, to: client, then: step.state, passKey: passKey) != .pass
        case .waitForRelease:
            return waitForRelease(code, client: client)
        }
    }

    private func waitForRelease(_ code: UInt16, client: IMKTextInput) -> Bool {
        // Chrome can deliver repeats directly to the page once marked text disappears.
        guard CGEventSource.keyState(.combinedSessionState, key: code) else {
            commitComposition(client)
            return true
        }

        let version = session.revision
        let marked = client.markedRange()
        guard version == session.revision, let composition = session.state.composition else { return true }
        guard marked.location != NSNotFound, marked.length == composition.text.utf16.count else {
            commitComposition(client)
            return true
        }

        let timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            guard !IsSecureEventInputEnabled(), self.owner != nil else {
                self.reset()
                return
            }
            if !CGEventSource.keyState(.combinedSessionState, key: code) {
                self.finishConfirmation(timer)
            }
        }
        confirmation = (timer, marked)
        return true
    }

    private func mark(_ shown: String, in client: IMKTextInput) {
        let cursor = NSRange(location: shown.utf16.count, length: 0)
        client.setMarkedText(NSAttributedString(string: shown), selectionRange: cursor, replacementRange: current)
    }

    @discardableResult
    private func finishConfirmation(_ timer: Timer) -> Bool {
        timer.invalidate()
        guard let pending = confirmation, pending.timer === timer else { return false }
        guard let client = owner as? IMKTextInput else {
            reset()
            return false
        }
        guard stillAllowed(client, at: session.revision) else { return false }

        let range = client.markedRange()
        guard confirmation?.timer === timer else { return false }
        guard range == pending.range, let composition = session.state.composition else {
            reset()
            return false
        }
        return commit(composition.text, to: client, then: .idle, passKey: false) == .consumed
    }

    private func present(_ client: IMKTextInput) -> Bool {
        let version = session.revision
        guard let composition = session.state.composition, let selection = composition.selection,
            stillAllowed(client, at: version)
        else { return false }

        let range = composition.range
        let marked = NSMutableAttributedString(string: composition.text)
        marked.addAttribute(.underlineStyle, value: NSUnderlineStyle.thick.rawValue, range: range)
        client.setMarkedText(marked, selectionRange: range, replacementRange: current)
        // Marking text can synchronously end the session or change the active client.
        guard stillAllowed(client, at: version) else { return true }

        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: range.location, lineHeightRectangle: &rect)
        guard stillAllowed(client, at: version) else { return true }

        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else {
            reset()
            return true
        }
        if panel == nil { panel = ChoicePanel() }
        panel?.show(selection, at: rect)
        panelWatch?.invalidate()
        panelWatch = nil
        // A focus change can enable secure input without sending another key to the IME.
        if panel?.isVisible == true {
            panelWatch = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
                guard let self else {
                    timer.invalidate()
                    return
                }
                if IsSecureEventInputEnabled() || self.owner == nil
                    || NSWorkspace.shared.frontmostApplication?.processIdentifier != pid
                    || self.panel?.isOnActiveSpace != true
                    || (AXIsProcessTrusted() && Self.focusedFieldIsSecure(pid) != false)
                {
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
        session.reset()
        owner = nil
        confirmation?.timer.invalidate()
        confirmation = nil
        dismiss()
    }

    private func commit(
        _ text: String, to client: IMKTextInput, then next: InputState,
        passKey: Bool
    ) -> InputSession.Delivery {
        reset()
        owner = client as AnyObject
        return session.commit(
            text, next: next, passKey: passKey,
            insert: { value in
                client.insertText(NSAttributedString(string: value), replacementRange: current)
            }, permitted: { allowed(client) }, mark: { mark($0, in: client) })
    }

    override func commitComposition(_ sender: Any!) {
        guard owner === sender as AnyObject, let client = sender as? IMKTextInput,
            let composition = session.state.composition
        else {
            reset()
            return
        }
        _ = commit(composition.text, to: client, then: .idle, passKey: false)
    }

    private func terminalProse(_ client: IMKTextInput) -> Bool {
        let cursor = client.selectedRange()
        guard cursor.location != NSNotFound, cursor.location > 0, cursor.length == 0 else { return false }
        let count = min(cursor.location, 256)
        let range = NSRange(location: cursor.location - count, length: count)
        guard let value = client.attributedSubstring(from: range)?.string, value.utf16.count == count else {
            return false
        }
        let line = value.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline }).last ?? ""
        // A partial command could look like a chat prompt.
        guard line.utf16.count < count || count == cursor.location else { return false }
        return Engine.isTerminalProse(String(line))
    }

    private func allowed(_ client: IMKTextInput) -> Bool {
        guard !IsSecureEventInputEnabled(), let app = client.bundleIdentifier(),
            !app.isEmpty, app != "com.apple.loginwindow", app != "com.apple.SecurityAgent",
            let front = NSWorkspace.shared.frontmostApplication,
            app == front.bundleIdentifier
        else { return false }
        // Never request Accessibility privileges. Use the upstream check when already trusted.
        return !AXIsProcessTrusted() || Self.focusedFieldIsSecure(front.processIdentifier) == false
    }

    private static func focusedFieldIsSecure(_ pid: pid_t) -> Bool? {
        let application = AXUIElementCreateApplication(pid)
        // 応答しないアプリからの取得で打鍵を長く止めない。
        AXUIElementSetMessagingTimeout(application, 0.02)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXFocusedUIElementAttribute as CFString, &value) == .success,
            let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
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
            let role = role as? String
        else { return nil }
        return [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) ? false : nil
    }

    private func stillAllowed(_ client: IMKTextInput, at version: UInt) -> Bool {
        guard session.revision == version else { return false }
        let permitted = allowed(client)
        guard session.revision == version else { return false }
        if !permitted { reset() }
        return permitted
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
