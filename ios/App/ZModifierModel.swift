import Foundation

// The modifier page's data model: four plain `Decodable` structs, copied verbatim from the hub's `GameModifier.swift`
// (#W2536). No SwiftUI view travels with them — the page itself is ours (`ZPanelPages.swift`).

struct ModifierPreset: Decodable, Identifiable {
    let labelZh: String
    let labelJa: String
    let labelEn: String
    let address: Int32
    let scale: Int
    let quickValues: [Int64]

    var id: Int32 { address }
    var displayAddress: String { "0x" + String(address, radix: 16, uppercase: true) }

    func label(_ locale: Locale) -> String {
        switch locale.languageCode {
        case "zh": return labelZh
        case "ja": return labelJa
        default: return labelEn
        }
    }
}




/// Why the host's modifier has no rows to show.
enum ZModifierStatus {
    /// Rows are available (or the host simply has not said otherwise).
    case ready
    /// The engine has not reached the game yet: retrying a moment later can succeed.
    case engineNotReady
    /// This game has no field table in the host's modifier at all.
    case noFieldTable
}

/// One row the host's modifier exposes: its own id (never renamed), a title, the current value and whether the row is a
/// lock (tapping it flips it) instead of a number.
struct ZModifierField {
    let id: String
    let title: String
    let value: Int64
    let locked: Bool
}

/// Per-game speed, stored under the module's own keys so a host's own preference cannot collide with ours.
enum ZGameOptions {
    static func speedKey(_ game: String) -> String { "zcontrol.game.speed." + game }

    static func speed(_ game: String) -> Double {
        let stored = UserDefaults.standard.object(forKey: speedKey(game)) as? Double
        let global = UserDefaults.standard.object(forKey: "zcontrol.speed.global") as? Double
        return max(0.5, min(8, stored ?? global ?? 1))
    }
}

struct CharacterEntry: Decodable, Identifiable {
    let id: Int
    let nameZh: String
    let nameJa: String
    let nameEn: String

    func name(_ locale: Locale) -> String {
        switch locale.languageCode {
        case "zh": return nameZh
        case "ja": return nameJa
        default: return nameEn
        }
    }
}

struct CharacterStatTemplate: Decodable, Identifiable {
    let labelZh: String
    let labelJa: String
    let labelEn: String
    let baseAddress: Int32
    let stride: Int32
    let scale: Int
    let quickValues: [Int64]

    var id: Int32 { baseAddress }

    func address(for charId: Int) -> Int32 {
        baseAddress + Int32(charId) * stride
    }

    func displayAddress(for charId: Int) -> String {
        "0x" + String(address(for: charId), radix: 16, uppercase: true)
    }

    func label(_ locale: Locale) -> String {
        switch locale.languageCode {
        case "zh": return labelZh
        case "ja": return labelJa
        default: return labelEn
        }
    }
}

struct CharacterModifierSpec: Decodable {
    let minCharId: Int
    let maxCharId: Int
    let levelBase: Int32
    let flagBase: Int32
    let activeMask: Int64
    let activeValue: Int64
    let recruitedMask: Int64
    let characters: [CharacterEntry]
    let stats: [CharacterStatTemplate]

    func coversAddress(_ address: Int32) -> Bool {
        for stat in stats where stat.stride > 0 {
            let delta = address - stat.baseAddress
            if delta % stat.stride == 0 {
                let cid = Int(delta / stat.stride)
                if cid >= minCharId && cid <= maxCharId { return true }
            }
        }
        return false
    }
}
