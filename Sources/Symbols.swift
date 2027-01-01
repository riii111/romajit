enum Symbols {
    private static let japanese = Dictionary(uniqueKeysWithValues: zip("/,.[]!?()~:;", "・、。「」！？（）〜：；"))

    static func display(_ key: Character) -> Character {
        japanese[key] ?? key
    }

    static func options(_ key: Character) -> [String]? {
        guard let ascii = key.asciiValue, (33...126).contains(ascii), !key.isLetter, !key.isNumber else { return nil }
        let half = String(key)
        let full = String(UnicodeScalar(0xFEE0 + Int(ascii))!)
        let first = String(display(key))
        switch key {
        case "[": return [first, "【", half, full, "『"]
        case "]": return [first, "】", half, full, "』"]
        default:
            if first == half || first == full { return [first, first == half ? full : half] }
            return [first, full, half]
        }
    }
}
