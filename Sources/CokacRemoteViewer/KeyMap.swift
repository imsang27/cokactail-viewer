/// macOS virtual key codes (Carbon kVK_*) to W3C `KeyboardEvent.code` / `key` values,
/// which is what the CokacRemote viewer sends to the host. The code names match the
/// CokacRemote macOS host table (PlatformInput.swift `keyCodes`), indexed by the same
/// virtual key codes.
enum KeyMap {
    struct Entry: Equatable {
        let code: String
        let key: String
        let shiftedKey: String?
        let legacyKeyCode: Int
        let location: Int
    }

    static let keys: [Int64: Entry] = buildKeys()

    /// NX_KEYTYPE_* media keys (aux control buttons) the host can receive.
    /// Brightness, keyboard illumination and eject have no host code: they are dropped.
    /// Apple keyboards report the next and previous track keys as FAST (19) and REWIND (20);
    /// NEXT (17) and PREVIOUS (18) come from other keyboards.
    static let media: [Int: Entry] = [
        0: Entry(code: "AudioVolumeUp", key: "AudioVolumeUp", shiftedKey: nil, legacyKeyCode: 175, location: 0),
        1: Entry(code: "AudioVolumeDown", key: "AudioVolumeDown", shiftedKey: nil, legacyKeyCode: 174, location: 0),
        7: Entry(code: "AudioVolumeMute", key: "AudioVolumeMute", shiftedKey: nil, legacyKeyCode: 173, location: 0),
        16: Entry(code: "MediaPlayPause", key: "MediaPlayPause", shiftedKey: nil, legacyKeyCode: 179, location: 0),
        17: Entry(code: "MediaTrackNext", key: "MediaTrackNext", shiftedKey: nil, legacyKeyCode: 176, location: 0),
        18: Entry(code: "MediaTrackPrevious", key: "MediaTrackPrevious", shiftedKey: nil, legacyKeyCode: 177, location: 0),
        19: Entry(code: "MediaTrackNext", key: "MediaTrackNext", shiftedKey: nil, legacyKeyCode: 176, location: 0),
        20: Entry(code: "MediaTrackPrevious", key: "MediaTrackPrevious", shiftedKey: nil, legacyKeyCode: 177, location: 0),
    ]

    private static func buildKeys() -> [Int64: Entry] {
        var map: [Int64: Entry] = [:]
        func add(_ vk: Int64, _ code: String, _ key: String, _ shifted: String? = nil, _ legacy: Int = 0, location: Int = 0) {
            map[vk] = Entry(code: code, key: key, shiftedKey: shifted, legacyKeyCode: legacy, location: location)
        }

        let letters: [(Int64, String)] = [
            (0, "a"), (1, "s"), (2, "d"), (3, "f"), (4, "h"), (5, "g"), (6, "z"), (7, "x"), (8, "c"), (9, "v"),
            (11, "b"), (12, "q"), (13, "w"), (14, "e"), (15, "r"), (16, "y"), (17, "t"), (31, "o"), (32, "u"),
            (34, "i"), (35, "p"), (37, "l"), (38, "j"), (40, "k"), (45, "n"), (46, "m"),
        ]
        for (vk, letter) in letters {
            let upper = letter.uppercased()
            add(vk, "Key" + upper, letter, upper, Int(upper.unicodeScalars.first!.value))
        }

        let digits: [(Int64, String, String)] = [
            (18, "1", "!"), (19, "2", "@"), (20, "3", "#"), (21, "4", "$"), (23, "5", "%"),
            (22, "6", "^"), (26, "7", "&"), (28, "8", "*"), (25, "9", "("), (29, "0", ")"),
        ]
        for (vk, digit, shifted) in digits {
            add(vk, "Digit" + digit, digit, shifted, Int(digit.unicodeScalars.first!.value))
        }

        add(27, "Minus", "-", "_", 189)
        add(24, "Equal", "=", "+", 187)
        add(33, "BracketLeft", "[", "{", 219)
        add(30, "BracketRight", "]", "}", 221)
        add(42, "Backslash", "\\", "|", 220)
        add(41, "Semicolon", ";", ":", 186)
        add(39, "Quote", "'", "\"", 222)
        add(43, "Comma", ",", "<", 188)
        add(47, "Period", ".", ">", 190)
        add(44, "Slash", "/", "?", 191)
        add(50, "Backquote", "`", "~", 192)
        add(10, "IntlBackslash", "§", "±", 0)
        add(93, "IntlYen", "¥", "|", 0)
        add(94, "IntlRo", "\\", "_", 0)

        add(36, "Enter", "Enter", nil, 13)
        add(48, "Tab", "Tab", nil, 9)
        add(49, "Space", " ", nil, 32)
        add(51, "Backspace", "Backspace", nil, 8)
        add(53, "Escape", "Escape", nil, 27)
        add(117, "Delete", "Delete", nil, 46)
        add(114, "Insert", "Insert", nil, 45)
        add(115, "Home", "Home", nil, 36)
        add(119, "End", "End", nil, 35)
        add(116, "PageUp", "PageUp", nil, 33)
        add(121, "PageDown", "PageDown", nil, 34)
        add(123, "ArrowLeft", "ArrowLeft", nil, 37)
        add(124, "ArrowRight", "ArrowRight", nil, 39)
        add(125, "ArrowDown", "ArrowDown", nil, 40)
        add(126, "ArrowUp", "ArrowUp", nil, 38)
        add(110, "ContextMenu", "ContextMenu", nil, 93)
        add(102, "Lang2", "Eisu", nil, 0)
        add(104, "Lang1", "KanaMode", nil, 0)

        // Modifiers (flagsChanged events).
        add(55, "MetaLeft", "Meta", nil, 91, location: 1)
        add(54, "MetaRight", "Meta", nil, 93, location: 2)
        add(56, "ShiftLeft", "Shift", nil, 16, location: 1)
        add(60, "ShiftRight", "Shift", nil, 16, location: 2)
        add(58, "AltLeft", "Alt", nil, 18, location: 1)
        add(61, "AltRight", "Alt", nil, 18, location: 2)
        add(59, "ControlLeft", "Control", nil, 17, location: 1)
        add(62, "ControlRight", "Control", nil, 17, location: 2)
        add(57, "CapsLock", "CapsLock", nil, 20)
        add(63, "Fn", "Fn", nil, 0)

        // Legacy volume key codes some keyboards send as ordinary keys.
        add(72, "AudioVolumeUp", "AudioVolumeUp", nil, 175)
        add(73, "AudioVolumeDown", "AudioVolumeDown", nil, 174)
        add(74, "AudioVolumeMute", "AudioVolumeMute", nil, 173)

        let functionKeys: [(Int64, Int)] = [
            (122, 1), (120, 2), (99, 3), (118, 4), (96, 5), (97, 6), (98, 7), (100, 8), (101, 9), (109, 10),
            (103, 11), (111, 12), (105, 13), (107, 14), (113, 15), (106, 16), (64, 17), (79, 18), (80, 19), (90, 20),
        ]
        for (vk, n) in functionKeys {
            add(vk, "F\(n)", "F\(n)", nil, 111 + n)
        }

        let numpadDigits: [(Int64, Int)] = [
            (82, 0), (83, 1), (84, 2), (85, 3), (86, 4), (87, 5), (88, 6), (89, 7), (91, 8), (92, 9),
        ]
        for (vk, n) in numpadDigits {
            add(vk, "Numpad\(n)", "\(n)", nil, 96 + n, location: 3)
        }
        add(65, "NumpadDecimal", ".", nil, 110, location: 3)
        add(67, "NumpadMultiply", "*", nil, 106, location: 3)
        add(69, "NumpadAdd", "+", nil, 107, location: 3)
        add(75, "NumpadDivide", "/", nil, 111, location: 3)
        add(78, "NumpadSubtract", "-", nil, 109, location: 3)
        add(81, "NumpadEqual", "=", nil, 187, location: 3)
        add(95, "NumpadComma", ",", nil, 0, location: 3)
        add(76, "NumpadEnter", "Enter", nil, 13, location: 3)
        add(71, "NumLock", "Clear", nil, 12, location: 3)

        return map
    }
}
