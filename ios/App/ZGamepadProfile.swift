import Foundation

// The gamepad page's model, copied from the hub's `ZGamepadProfile.swift` (#W2536). The SwiftUI editor that shared
// that file is not carried: the page is ours (`ZPanelPages.swift`). Preference keys are the module's own.

struct ZPadAction: Codable, Hashable {
    enum Kind: String, Codable, CaseIterable {
        case none, key, combination, mouse, wheel, joyButton, skip, menu, toggleTouch, toggleCursor, screenshot
    }
    var kind: Kind = .none
    var code: Int32 = 0
    var modifier: Int32 = 17
    var toggle = false

    static func key(_ code: Int32) -> Self { Self(kind: .key, code: code) }
    static func click(_ code: Int32) -> Self { Self(kind: .mouse, code: code) }
    static let skip = Self(kind: .skip)

    private var hasInvalidJoystickCode: Bool { kind == .joyButton && !(0...31).contains(code) }
    var restored: Self { hasInvalidJoystickCode ? Self() : self }

    func selecting(_ kind: Kind) -> Self {
        var action = self
        action.kind = kind
        if action.hasInvalidJoystickCode { action.code = 0 }
        return action
    }
}

enum PadAxisMode: String, Codable, CaseIterable {
    case none, cursor, arrows, wasd, wheel, joystick
}

struct ZPadControl: Codable, Identifiable {
    enum Shape: String, Codable, CaseIterable { case round, square, pill }
    var id = UUID()
    var title: String
    var x: Double
    var y: Double
    var scale = 1.0
    var opacity = 0.72
    var visible = true
    var shape = Shape.round
    var action = ZPadAction()
    var axis: PadAxisMode?
}

struct ZGamepadProfile: Codable {
    var touchEnabled = true
    var controllerEnabled = true
    var opacity = 0.85
    var scale = 1.0
    var cursorSpeed = 1.0
    var deadZone = 0.18
    var stick = PadAxisMode.cursor
    var rightStick = PadAxisMode.wheel
    var dpad = PadAxisMode.arrows
    var swapFaceButtons = false
    var rumbleEnabled: Bool?
    var controls = ZGamepadProfile.visualNovel
    var bindings = ZGamepadProfile.defaultBindings

    static let slots = ["A", "B", "X", "Y", "L1", "R1", "L2", "R2", "L3", "R3", "Menu", "Options", "↑", "↓", "←", "→"]
    private static let arrowKeys: [String: Int32] = ["↑": 38, "↓": 40, "←": 37, "→": 39]
    static let defaultBindings: [String: ZPadAction] = [
        "A": .click(1), "B": .click(2), "X": .key(32), "Y": .key(13),
        "L1": ZPadAction(kind: .wheel, code: 1), "R1": ZPadAction(kind: .wheel, code: -1),
        "L2": .key(27), "R2": ZPadAction(kind: .skip, toggle: true),
        "L3": .key(16), "R3": ZPadAction(kind: .screenshot),
        "Menu": ZPadAction(kind: .menu), "Options": ZPadAction(kind: .toggleCursor)
    ]

    func binding(for slot: String) -> ZPadAction {
        if let action = bindings[slot] { return action }
        if dpad == .arrows, let key = Self.arrowKeys[slot] { return .key(key) }
        return ZPadAction()
    }

    static var visualNovel: [ZPadControl] {
        [
            ZPadControl(title: "Esc", x: 0.92, y: 0.22, action: .key(27)),
            ZPadControl(title: "Ctrl", x: 0.84, y: 0.22, action: .skip),
            ZPadControl(title: "L", x: 0.87, y: 0.78, action: .click(1)),
            ZPadControl(title: "R", x: 0.94, y: 0.67, action: .click(2)),
            ZPadControl(title: "＋", x: 0.13, y: 0.78, scale: 1.5, axis: .cursor)
        ]
    }

    static var rpg: [ZPadControl] {
        [
            ZPadControl(title: "Esc", x: 0.92, y: 0.22, action: .key(27)),
            ZPadControl(title: "Ctrl", x: 0.84, y: 0.22, action: .skip),
            ZPadControl(title: "A", x: 0.89, y: 0.82, action: .key(13)),
            ZPadControl(title: "B", x: 0.94, y: 0.65, action: .key(27)),
            ZPadControl(title: "＋", x: 0.13, y: 0.78, scale: 1.6, shape: .square, axis: .arrows)
        ]
    }
}

extension ZGamepadProfile {
    /// The JSON the engine actually reads (`input.c:4047-4123`): it silently ignores unknown keys, so only its own
    /// `physical` / `virtual` / `bindings` are sent. Fields the engine has no key for stay local (#W2555).
    func engineJSON() -> [String: Any] {
        func mode(_ value: PadAxisMode) -> Int {
            switch value {
            case .none: return 0
            case .cursor: return 1
            case .arrows: return 2
            case .wasd: return 3
            case .wheel: return 4
            case .joystick: return 5
            }
        }
        /** 1 = virtual key, 2 = mouse button, 3 = wheel, 4 = Ctrl, 6 = key combination, 7 = EMU command. */
        func kind(_ value: ZPadAction.Kind) -> Int {
            switch value {
            case .key, .joyButton: return 1
            case .mouse: return 2
            case .wheel: return 3
            case .skip: return 4
            case .combination: return 6
            case .menu, .toggleTouch, .toggleCursor, .screenshot: return 7
            case .none: return 1
            }
        }
        let slots = ZGamepadProfile.slots
        var bindings: [String: Any] = [:]
        for index in 0..<17 {
            let action = index < slots.count ? binding(for: slots[index]) : ZPadAction()
            bindings[String(index)] = [
                "type": kind(action.kind),
                "code": Int(action.code),
                "code2": Int(action.modifier),
                "toggle": action.toggle ? 1 : 0
            ]
        }
        return [
            "physical": [
                "enabled": controllerEnabled ? 1 : 0,
                "swapAbXy": swapFaceButtons ? 1 : 0,
                "leftStickMode": mode(stick),
                "rightStickMode": mode(rightStick),
                "dpadMode": mode(dpad),
                "deadzonePct": min(45, max(5, Int((deadZone * 100).rounded()))),
                "cursorSpeedPct": min(300, max(20, Int((cursorSpeed * 100).rounded()))),
                "rumbleEnabled": (rumbleEnabled ?? false) ? 1 : 0,
                "bindings": bindings
            ],
            "virtual": [
                "leftStickMode": mode(stick),
                "rightStickMode": mode(rightStick)
            ]
        ]
    }
}

enum ZGamepadProfiles {
    private static func key(_ game: String?) -> String {
        "zcontrol.gamepad." + (game.map { Data($0.utf8).base64EncodedString() } ?? "global")
    }

    static func hasOverride(_ game: String) -> Bool { UserDefaults.standard.data(forKey: key(game)) != nil }

    static func load(_ game: String?) -> ZGamepadProfile {
        if let data = UserDefaults.standard.data(forKey: key(game)),
           var profile = try? JSONDecoder().decode(ZGamepadProfile.self, from: data) {
            profile.bindings = profile.bindings.mapValues(\.restored)
            for index in profile.controls.indices {
                profile.controls[index].action = profile.controls[index].action.restored
            }
            return profile
        }
        return game == nil ? ZGamepadProfile() : load(nil)
    }

    static func save(_ profile: ZGamepadProfile, for game: String?) {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: key(game))
        }
    }

    static func reset(_ game: String?) { UserDefaults.standard.removeObject(forKey: key(game)) }
}

/// Identifies the slot being edited.
struct SlotEdit: Identifiable {
    let id: String
}

#if os(iOS)
func axisText(_ mode: PadAxisMode) -> String {
    switch mode {
    case .none: return ZHubLanguage.text("None")
    case .cursor: return ZHubLanguage.text("Mouse cursor")
    case .arrows: return ZHubLanguage.text("Arrow keys")
    case .wasd: return "WASD"
    case .wheel: return ZHubLanguage.text("Scroll")
    case .joystick: return "Joystick"
    }
}

func shapeText(_ shape: ZPadControl.Shape) -> String {
    switch shape {
    case .round: return ZHubLanguage.text("Round")
    case .square: return ZHubLanguage.text("Square")
    case .pill: return ZHubLanguage.text("Pill")
    }
}

func kindText(_ kind: ZPadAction.Kind) -> String {
    switch kind {
    case .none: return ZHubLanguage.text("None")
    case .key: return ZHubLanguage.text("Key")
    case .combination: return ZHubLanguage.text("Key combination")
    case .mouse: return ZHubLanguage.text("Mouse button")
    case .wheel: return ZHubLanguage.text("Scroll")
    case .joyButton: return ZHubLanguage.text("Gamepad button")
    case .skip: return ZHubLanguage.text("Ctrl skip")
    case .menu: return ZHubLanguage.text("Game menu")
    case .toggleTouch: return ZHubLanguage.text("Toggle touch controls")
    case .toggleCursor: return ZHubLanguage.text("Toggle cursor")
    case .screenshot: return ZHubLanguage.text("Screenshot")
    }
}

#endif
