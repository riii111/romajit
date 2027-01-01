import AppKit
import Carbon

let app = NSApplication.shared
let window = NSWindow(
    contentRect: NSRect(x: 80, y: 240, width: 480, height: 70), styleMask: [.titled],
    backing: .buffered, defer: false)
let view = NSTextView(frame: window.contentView!.bounds)
let keyCodes: [Character: Int] = [
    "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D,
    "e": kVK_ANSI_E, "g": kVK_ANSI_G, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
    "k": kVK_ANSI_K, "n": kVK_ANSI_N, "o": kVK_ANSI_O, "p": kVK_ANSI_P,
    "r": kVK_ANSI_R, "s": kVK_ANSI_S, "u": kVK_ANSI_U, "w": kVK_ANSI_W,
    "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
    "-": kVK_ANSI_Minus, " ": kVK_Space, "\r": kVK_Return,
    "↓": kVK_DownArrow, "↑": kVK_UpArrow, "←": kVK_LeftArrow,
]

func runTests() {
    view.inputContext?.activate()
    check(("a", "あ"))
    for spelling in ["rebyuu", "rebyu-"] {
        check(("CodexdePRwo" + spelling, "CodexでPRをレビュー"), ("suru", "CodexでPRをレビューする"))
    }
    check(("nyuu", "入"), ("r", "入r"), ("y", "入ry"), ("o", "入りょ"), ("k", "入りょk"), ("u", "入力"))
    check(("gobyuu", "誤謬"))
    check(("kanji", "感じ"), (" ", "漢字"), ("↓", "幹事"), ("↑", "漢字"))
    for move in ["←", "↓←"] {
        check(("kanjinyuuryoku", "感じ入力"), (move, "感じ入力"), (" ", "漢字入力"))
    }
    exit(0)
}

func check(_ steps: (String, String)...) {
    view.string = ""
    view.setSelectedRange(NSRange(location: 0, length: 0))
    var input = ""
    for (keys, expected) in steps {
        for key in keys {
            input.append(key)
            guard send(key) else { fail("IME did not handle \(input.debugDescription)") }
        }
        guard view.string == expected, view.hasMarkedText(),
            view.markedRange() == NSRange(location: 0, length: expected.utf16.count)
        else {
            let match = zip(view.string, expected).prefix { $0 == $1 }.count
            fail(
                "After \(input.debugDescription), expected marked text \(expected). Matched \(match) characters, actual range \(view.markedRange())"
            )
        }
    }

    guard let (_, expected) = steps.last else { fail("Missing test steps") }
    guard send("\r"), !view.hasMarkedText(), view.string == expected else {
        fail("Expected Enter to commit \(expected)")
    }
    print("PASS \(input.debugDescription) → \(expected)")
}

func send(_ key: Character) -> Bool {
    guard app.isActive, window.isKeyWindow, window.firstResponder === view, romajitSelected() else {
        fail("Test window lost focus or input source changed")
    }
    guard let code = keyCodes[Character(key.lowercased())],
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true)
    else { fail("Cannot create key event for \(key.debugDescription)") }
    event.flags = key.isUppercase ? .maskShift : []

    // Keep events inside this text view even if another application takes focus.
    guard let localEvent = NSEvent(cgEvent: event), let context = view.inputContext else {
        fail("Cannot dispatch key to the test input context")
    }
    return context.handleEvent(localEvent)
}

func romajitSelected() -> Bool {
    guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
        let id = TISGetInputSourceProperty(source, kTISPropertyInputSourceID)
    else { return false }
    let name = Unmanaged<CFString>.fromOpaque(id).takeUnretainedValue() as String
    return name == "io.github.riii111.inputmethod.Romajit.Japanese"
}

func fail(_ message: String) -> Never {
    fputs("FAIL \(message)\n", stderr)
    exit(1)
}

guard romajitSelected() else { fail("Select Romajit before running the test") }
window.title = "Romajit input test"
view.isRichText = false
view.isAutomaticTextReplacementEnabled = false
view.isAutomaticSpellingCorrectionEnabled = false
view.isAutomaticQuoteSubstitutionEnabled = false
view.isAutomaticDashSubstitutionEnabled = false
window.contentView = view
app.setActivationPolicy(.regular)
DispatchQueue.main.async {
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(view)
    app.activate(ignoringOtherApps: true)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { runTests() }
}

DispatchQueue.global().asyncAfter(deadline: .now() + 15) { fail("Timed out") }
app.run()
