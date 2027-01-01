// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Carbon
import InputMethodKit

guard let path = Bundle.main.resourcePath else { exit(1) }
if CommandLine.arguments.contains("--check") {
    checkUserProperNouns(path)
    checkComposition()
    checkCandidates()
    checkMixedText()
    checkInputState()
    checkKeymap()
    checkReentrantCommit()
    exit(0)
}
guard Engine.open(path) else { exit(1) }
guard let id = Bundle.main.bundleIdentifier,
      let server = IMKServer(name: id + "_Connection", bundleIdentifier: id) else { exit(1) }
withExtendedLifetime(server) { NSApplication.shared.run() }
