import Foundation

func checkUserProperNouns(_ resources: String) {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appendingPathComponent("propernouns.txt")
    let input = "sakurano" + "wotsukau"
    precondition(Engine.open(resources, userPath: file.path))
    let before = Engine.convert(input)
    precondition(before == "桜のを使う")
    precondition(Engine.convert("rebyuu") == "レビュー")
    let bundled = Engine.convert("kyouhaharnexusnosakujo")
    precondition(bundled == "今日はharnexusの削除")
    precondition(Engine.open(resources, userPath: directory.path))
    precondition(Engine.convert(input) == before && Engine.convert("kyouhaharnexusnosakujo") == bundled)
    try! "sakurano\nrebyuu\nxrebyuu\n".write(to: file, atomically: true, encoding: .utf8)
    precondition(Engine.convert(input) == before)
    precondition(Engine.open(resources, userPath: file.path))
    let after = Engine.convert(input)
    precondition(after == "sakuranoを使う" && Engine.convert("kyouhaharnexusnosakujo") == bundled)
    precondition(Engine.convert("rebyuu") == "rebyuu")
    precondition(Engine.convert("xrebyuu") == "xrebyuu")
    precondition(Engine.convert("rebyuuwotsukau") == "rebyuuを使う")
    precondition(Engine.convert("xrebyuuwotsukau") == "xrebyuuを使う")
    var composition = Composition()
    var committed = ""
    for key in input { committed += composition.append(key) ?? "" }
    precondition(committed + composition.text == after)
    print("user dictionary: \(before) → \(after)")
    try! FileManager.default.removeItem(at: file)
    precondition(Engine.open(resources, userPath: file.path))
    precondition(Engine.convert(input) == before && Engine.convert("kyouhaharnexusnosakujo") == bundled)
    precondition(Engine.convert("rebyuu") == "レビュー")
    try! Data([0xff]).write(to: file)
    precondition(Engine.open(resources, userPath: file.path))
    precondition(Engine.convert(input) == before && Engine.convert("kyouhaharnexusnosakujo") == bundled)
}
