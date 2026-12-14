import Foundation

// MARK: - The game a session belongs to

/// What the overlay knows about the game it decorates: an identifier for its saved state (bar edge, guide place, pad
/// profile, speed) and the modifier catalog the page draws from. A host with no catalog simply shows an empty page.
struct ZGameSession {
    var id: String
    var title: String
    var catalog: ZModifierCatalog?

    init(id: String, title: String = "", catalog: ZModifierCatalog? = nil) {
        self.id = id
        self.title = title
        self.catalog = catalog
    }
}

/// The modifier data for one game: the flat presets and, when the game has character stats, the character spec.
struct ZModifierCatalog {
    var modifierPresets: [ModifierPreset]
    var characterModifier: CharacterModifierSpec?

    init(modifierPresets: [ModifierPreset] = [], characterModifier: CharacterModifierSpec? = nil) {
        self.modifierPresets = modifierPresets
        self.characterModifier = characterModifier
    }
}

// MARK: - Strings

/// The overlay's labels. English keys are the strings themselves; a host that ships `zh-Hans.lproj` / `ja.lproj` in its
/// bundle gets its own translations with no code change, and a host with no tables simply shows the key.
enum ZControlText {
    static func text(_ key: String) -> String {
        let code = Locale.preferredLanguages.first
            .map { Locale(identifier: $0).languageCode ?? "en" } ?? "en"
        let language: String
        switch code {
        case "zh": language = "zh-Hans"
        case "ja": language = "ja"
        default: language = "en"
        }
        return bundle(for: language)?.localizedString(forKey: key, value: key, table: nil) ?? key
    }

    private static func bundle(for language: String) -> Bundle? {
        guard let url = Bundle.main.url(forResource: language, withExtension: "lproj") else { return nil }
        return Bundle(url: url)
    }
}

// MARK: - The runtime the overlay drives

/// The four things the overlay asks of a runtime: the fast-forward latch, a screenshot, a held right click and the
/// profile-changed hook the gamepad page fires. The hub's input runtime is not carried: the host provides these.
protocol ZOverlayRuntime: AnyObject {
    var skipEnabled: Bool { get }
    func toggleSkip()
    func screenshot()
    func rightClick()
    func editedProfile()
}

/// The default runtime: every call is one `ZEngineHost` call.
final class ZHostRuntime: ZOverlayRuntime {
    private(set) var skipEnabled = false

    init() {}

    func toggleSkip() {
        let next = !skipEnabled
        let code = ZHost.engine.fastForward(next)
        guard code >= 0 else {
            NSLog("[ZControl] fast-forward failed code=%d", code)
            return
        }
        skipEnabled = next
        NSLog("[ZControl] skip on=%@", skipEnabled ? "yes" : "no")
    }

    func screenshot() {
        let code = ZHost.engine.screenshot()
        NSLog("[ZControl] screenshot code=%d", code)
    }

    func rightClick() {
        _ = ZHost.engine.sendMouseButton(1, pressed: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.055) {
            _ = ZHost.engine.sendMouseButton(1, pressed: false)
        }
    }

    func editedProfile() {}
}
