// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
import Foundation

func checkComposition() {
    func input(_ keys: String, _ expected: String) -> Composition {
        var state = Composition()
        var committed = ""
        for ch in keys { committed += state.append(ch) ?? "" }
        precondition(committed + state.text == expected && !state.isEmpty)
        return state
    }
    for (keys, expected) in [("kyouha.", "今日は。"), ("kyouha,!?~:;", "今日は、！？〜：；"),
                             ("[kanji]", "「感じ」"), ("(kinou)", "（昨日）"),
                             ("hello!", "hello!"), ("array[i]", "array[i]"),
                             ("hello=kyouha.", "hello=kyouha."), ("+kyouha", "+kyouha"),
                             ("hello,kyouha.", "hello,kyouha."), ("foo;kyouha.", "foo;kyouha."),
                             ("https://example.com/a", "https://example.com/a"),
                             ("kyouhaharnexus.", "今日はharnexus。"), ("[]", "「」"),
                             ("[hello]", "[hello]"), ("array[]", "array[]"),
                             ("kyouha.`kanji`kinou.", "今日は。`kanji`昨日。"),
                             ("`kyouha`", "`kyouha`"), ("```rust", "```rust"), ("![]()", "![]()"),
                             ("[[kanji]]", "[[感じ]]"), ("[kanji](url)", "[感じ](url)"),
                             ("~~kanji~~", "~~感じ~~"), ("!=", "!="), ("~/", "~/"), (".env", ".env"), (".kyouha", "。今日は")] {
        _ = input(keys, expected)
    }
    for (key, mark) in zip(",.[]!?()~:;", "、。「」！？（）〜：；") {
        var single = input(String(key), String(mark))
        precondition(single.hasSuffix)
        single.backspace()
        precondition(single.isEmpty)
    }
    var typing = Composition()
    let frames = ["入", "入r", "入ry", "入りょ", "入りょk", "入力", "入力c", "入力ch", "入力ちゅ", "入力中"]
    for (index, key) in "nyuuryokuchuu".enumerated() {
        _ = typing.append(key)
        if index >= 3 { precondition(typing.text == frames[index - 3]) }
    }
    typing.backspace()
    precondition(typing.text == "にゅうりょくちゅ")
    for (raw, first, next) in [("utta", "売った", "打った"), ("itta", "言った", "行った"),
                               ("katta", "買った", "勝った"), ("kitte", "切って", "切手")] {
        var state = input(raw, first)
        precondition(state.startSelection(space: true))
        precondition(state.selection?.choice == first)
        state.selection?.cycle(1)
        precondition(state.text == next)
    }
    var edit = input("sakujo", "削除")
    edit.backspace()
    precondition(edit.text == "さく" && edit.startSelection(space: true))
    edit.selection?.cycle(1)
    precondition(edit.text == "咲く")
    edit.selection = nil
    for key in "jo" { _ = edit.append(key) }
    precondition(edit.text == "削除")
    for expected in ["さく", "さ", ""] {
        edit.backspace()
        precondition(edit.text == expected)
    }
    var mixedEdit = input("harnexusnosakujo", "harnexusの削除")
    for expected in ["harnexusのさく", "harnexusのさ", "harnexusの", "harnexus", "harnexu"] {
        mixedEdit.backspace()
        precondition(mixedEdit.text == expected)
    }
    var doubled = input("utta", "売った")
    doubled.backspace()
    precondition(doubled.text == "うっ")
    doubled.backspace()
    precondition(doubled.text == "う")
    for key in ["monitor", "dinner", "garageband", "harnexus", "sabiql", "Neovim", "useEffect", "task-dispatch"] {
        var english = Composition()
        for (index, ch) in key.enumerated() {
            _ = english.append(ch)
            precondition(english.text == Engine.convert(String(key.prefix(index + 1))))
        }
        precondition(english.text == key)
        for removed in 1...key.count {
            english.backspace()
            precondition(english.text == String(key.dropLast(removed)))
        }
    }
    var compound = input("nihongo", "日本語")
    for key in "nyuuryoku" {
        _ = compound.append(key)
        precondition(compound.text.hasPrefix("日本語"))
    }
    precondition(compound.text == "日本語入力")
    for (keys, expected) in [("nyuuryo.", "入りょ。"), ("[nyuuryo]", "「入りょ」"),
                             ("nyuuryo,kyouha.", "入りょ、今日は。"), ("monitor.", "monitor.")] {
        _ = input(keys, expected)
    }
    var partial = input("nyuuryo", "入りょ")
    precondition(partial.startSelection(space: true) && partial.text == "入りょ")
    precondition(partial.selection?.range == NSRange(location: 0, length: 3))
    partial.selection?.cycle(-1)
    precondition(partial.text == "nyuuryo")
    partial.selection?.cycle(1)
    partial.selection?.cycle(1)
    precondition(partial.text != "入りょ" && partial.text != "nyuuryo")
    partial.selection = nil
    precondition(partial.text == "入りょ")
    _ = partial.append("k")
    _ = partial.append("u")
    precondition(partial.text == "入力")
    var forms = input("sakujo", "削除")
    for (target, expected) in [(Composition.Form.hiragana, "さくじょ"), (.katakana, "サクジョ"),
                               (.halfKana, "ｻｸｼﾞｮ"), (.wideLatin, "ｓａｋｕｊｏ"), (.latin, "sakujo")] {
        precondition(forms.apply(target) && forms.text == expected)
    }
    precondition(forms.apply(.katakana) && forms.startSelection(space: true))
    forms.selection?.cycle(1)
    precondition(forms.text == "削除")
    precondition(forms.apply(.hiragana) && forms.text == "さくじょ")
    var formMixed = input("harnexusnosakujo", "harnexusの削除")
    precondition(formMixed.apply(.katakana) && formMixed.text == "harnexusノサクジョ")
    for keys in ["rebyuu", "rebyu-"] {
        var review = input(keys, "レビュー")
        precondition(review.apply(.hiragana) && review.text == "れびゅー")
        precondition(review.apply(.latin) && review.text == keys)
        review = input(keys, "レビュー")
        review.backspace()
        precondition(review.text == "れびゅ")
        review.backspace()
        precondition(review.text == "れ")
        review.backspace()
        precondition(review.isEmpty)
    }
    var gobyuu = input("gobyuu", "誤謬")
    precondition(gobyuu.apply(.hiragana) && gobyuu.text == "ごびゅう")
    let reviewKeys = "CodexdePRworebyuusuru"
    precondition(Engine.candidates(reviewKeys, isReading: false)?.compactMap(\.first).joined() == "CodexでPRをレビューする")
    var mixedReview = input(reviewKeys, "CodexでPRをレビューする")
    precondition(mixedReview.apply(.latin) && mixedReview.text == reviewKeys)
    var box = Composition(context: input("-", "-").afterSpace)
    _ = box.append("[")
    precondition(box.text == "[")
    box = Composition(context: box.afterSpace)
    _ = box.append("]")
    precondition(box.text == "]")
    precondition(!Engine.isTerminalProse("ls -la") && !Engine.isTerminalProse("git --help"))
    precondition(Engine.isTerminalProse("› ") && Engine.isTerminalProse("// "))
    precondition(Engine.isTerminalProse("let s = \""))
    var index = Composition(afterDigit: true)
    precondition(index.append("]") == nil && index.text == "]")
    var picked = input("[kanji", "「感じ")
    precondition(picked.startSelection(space: true))
    picked.selection?.cycle(1)
    precondition(picked.range == NSRange(location: 1, length: 2))
    precondition(picked.append("]") == nil && picked.text == "「漢字」")
    picked.backspace()
    precondition(picked.text == "「漢字")
}

func checkCandidates() {
    guard var single = Selection("kanji", preview: Engine.convert("kanji")),
          single.choice == "感じ", var yesterday = Selection("kinou", preview: Engine.convert("kinou")), yesterday.text == "昨日", Selection("hello", preview: Engine.convert("hello")) == nil,
          var mixed = Selection("kyouhaharnexusnokanji", preview: Engine.convert("kyouhaharnexusnokanji")) else { exit(2) }
    yesterday.cycle(1)
    guard yesterday.text == "機能" else { exit(7) }
    single.cycle(1)
    guard single.text == "漢字" else { exit(3) }
    single.cycle(-1)
    guard single.text == "感じ" else { exit(4) }
    mixed.cycle(1)
    mixed.cycle(1)
    let corrected = mixed.text
    mixed.move(-1)
    mixed.move(-1)
    guard mixed.choice == "今日は", corrected == "今日はharnexusの漢字" else { exit(5) }
    mixed.move(1)
    mixed.move(1)
    guard mixed.choice == "漢字", mixed.text == corrected else { exit(6) }
    print("感じ → 漢字 /", corrected)
}

func checkMixedText() {
    let samples = [
        ("kyouha", "今日は"),
        ("kyouhaharnexus", "今日はharnexus"),
        ("kyouhaharnexustosabiql", "今日はharnexusとsabiql"),
        ("harnexusnokaihatu", "harnexusの開発"),
        ("sabiqlwotsukatteiru", "sabiqlを使っている"),
        ("CodexdePRworebyuusuru", "CodexでPRをレビューする"),
        ("CodexdePRworebyu-suru", "CodexでPRをレビューする"),
        ("KtordeAPIwojissousuru", "KtorでAPIを実装する"),
        ("AlloyDBnisetsuzokusuru", "AlloyDBに接続する"),
        ("Neovimwohiraku", "Neovimを開く"),
        ("OpenTelemetrywotamesu", "OpenTelemetryを試す"),
        ("useEffectwokesu", "useEffectを消す"),
        ("task-dispatchwoyomu", "task-dispatchを読む")
    ]
    for (input, expected) in samples {
        let result = Engine.convert(input)
        precondition(result == expected, input + " -> " + result)
        print(result)
    }

    let resources = URL(fileURLWithPath: Bundle.main.resourcePath!, isDirectory: true)
    let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try! FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: false)
    defer {
        precondition(Engine.open(resources.path))
        try! FileManager.default.removeItem(at: temporary)
    }
    try! FileManager.default.createSymbolicLink(at: temporary.appendingPathComponent("meltype.dic"), withDestinationURL: resources.appendingPathComponent("meltype.dic"))
    try! "Codex\nrebyuu\nxrebyuu\n".write(to: temporary.appendingPathComponent("propernouns.txt"), atomically: true, encoding: .utf8)
    precondition(Engine.open(temporary.path))
    precondition(Engine.convert("rebyuu") == "rebyuu")
    precondition(Engine.convert("xrebyuu") == "xrebyuu")
}
