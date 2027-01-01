enum Symbols {
    private static let japanese = Dictionary(uniqueKeysWithValues: zip("/,.[]!?()~:;", "・、。「」！？（）〜：；"))
    private static let halfKana = Dictionary(uniqueKeysWithValues: zip("/,.[]", "･､｡｢｣"))

    static func display(_ key: Character) -> Character {
        japanese[key] ?? key
    }

    static func format(_ key: Character, as form: Composition.Form) -> Character? {
        guard let ascii = key.asciiValue, (33...126).contains(ascii), !key.isLetter, !key.isNumber,
            let wide = UnicodeScalar(0xFEE0 + Int(ascii))
        else { return nil }
        switch form {
        case .hiragana, .katakana: return japanese[key] ?? Character(wide)
        case .halfKana: return halfKana[key] ?? key
        case .wideLatin: return Character(wide)
        case .latin: return key
        }
    }

    static func options(_ key: Character) -> [String]? {
        guard let wide = format(key, as: .wideLatin) else { return nil }
        let half = String(key)
        let full = String(wide)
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
