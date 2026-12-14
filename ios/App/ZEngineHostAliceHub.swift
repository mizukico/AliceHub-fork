import UIKit

/// The AliceHub implementation of `ZEngineHost`.
///
/// What works today: the presentation hold and the whole input path go to `ZControlHostBridge.h` (the engine bridge fills
/// those hooks next round), quitting goes to AliceHub's own `alicehub_ios_request_quit`, and the canvas is the window the
/// overlay lives on. The rest — step counter, game globals, speed, fast-forward, screenshot, return to title, the movie
/// probe — answer "not wired" once and are logged, so the UI shows every control and a device log says what is missing.
final class ZEngineHostAliceHub: ZEngineHost {
    private weak var window: UIWindow?
    /// One line per operation, not one per key press.
    private var reported: Set<String> = []
    private let lock = NSLock()

    init(window: UIWindow?) {
        self.window = window
    }

    /// The op codes of `alicehub_zcontrol_send_input`, as plain integers: keeping them here means Swift does not depend
    /// on how clang imports the header's macros.
    private enum InputOp {
        static let key: Int32 = 1
        static let mouseButton: Int32 = 2
        static let mouseMove: Int32 = 3
        static let mouseWheel: Int32 = 4
        static let cursorMode: Int32 = 5
    }

    /// Marks an operation as not wired and reports it once.
    @discardableResult
    private func notWired(_ op: String) -> Int32 {
        lock.lock()
        let first = reported.insert(op).inserted
        lock.unlock()
        if first { NSLog("[ZControl] alicehub host op=%@ not wired", op) }
        return -1
    }

    // MARK: - Presentation

    func setPresentHold(_ on: Bool) -> Int32 {
        let code = alicehub_zcontrol_set_present_hold(on ? 1 : 0)
        NSLog("[ZControl] alicehub host op=setPresentHold on=%d code=%d", on ? 1 : 0, code)
        return code
    }

    func isModalMoviePlaying() -> Bool { alicehub_zcontrol_movie_playing() != 0 }

    func stepCount() -> Int64 { Int64(notWired("stepCount")) }

    /// The engine's own canvas (letterbox excluded); the window's pixels are only a fallback for a bridge that is not
    /// answering yet.
    func canvasSize() -> CGSize {
        var width: Int32 = 0
        var height: Int32 = 0
        if alicehub_zcontrol_canvas_size(&width, &height) == 0, width > 1, height > 1 {
            return CGSize(width: CGFloat(width), height: CGFloat(height))
        }
        guard let window else { return CGSize(width: 1, height: 1) }
        let scale = window.screen.scale
        return CGSize(width: max(1, window.bounds.width * scale),
                      height: max(1, window.bounds.height * scale))
    }

    // MARK: - Input

    func sendKey(_ vk: Int32, pressed: Bool) -> Int32 {
        send(InputOp.key, Int(vk), pressed ? 1 : 0)
    }

    func sendMouseButton(_ button: Int32, pressed: Bool) -> Int32 {
        send(InputOp.mouseButton, Int(button), pressed ? 1 : 0)
    }

    func sendMouseMove(_ dx: Int32, _ dy: Int32) -> Int32 {
        send(InputOp.mouseMove, Int(dx), Int(dy))
    }

    func sendMouseWheel(_ delta: Int32) -> Int32 {
        send(InputOp.mouseWheel, Int(delta), 0)
    }

    func sendPointer(_ x: Int32, _ y: Int32) -> Int32 {
        let code = alicehub_zcontrol_send_pointer(x, y)
        if code < 0 {
            lock.lock()
            let first = reported.insert("sendPointer").inserted
            lock.unlock()
            if first { NSLog("[ZControl] alicehub host op=sendPointer code=%d not delivered", code) }
        }
        return code
    }

    func cancelInput() -> Int32 {
        let code = alicehub_zcontrol_cancel_input()
        NSLog("[ZControl] alicehub host op=cancelInput code=%d", code)
        return code
    }

    /// The engine's cursor, 0…1 of the picture, plus its own visible flag (#W2565).
    func cursorState() -> ZCursorState {
        var x = 0.5
        var y = 0.5
        var visible: Int32 = 0
        guard alicehub_zcontrol_cursor_state(&x, &y, &visible) >= 0 else {
            return ZCursorState(x: 0.5, y: 0.5, visible: false)
        }
        return ZCursorState(x: min(1, max(0, x)), y: min(1, max(0, y)), visible: visible != 0)
    }

    /// The picture's rect in window points; the bridge falls back to the whole window when the letterbox is unknown.
    func canvasRect() -> CGRect? {
        var x = 0.0
        var y = 0.0
        var width = 0.0
        var height = 0.0
        guard alicehub_zcontrol_canvas_rect(&x, &y, &width, &height) == 0, width > 1, height > 1 else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    func setCursorMode(_ on: Bool) -> Int32 {
        send(InputOp.cursorMode, on ? 1 : 0, 0)
    }

    private func send(_ op: Int32, _ a: Int, _ b: Int) -> Int32 {
        let code = alicehub_zcontrol_send_input(op, Int32(a), Int32(b))
        // Input is the hot path: one line per event would drown the log, so only a failure is reported, once per op.
        if code < 0 {
            lock.lock()
            let key = "sendInput(\(op))"
            let first = reported.insert(key).inserted
            lock.unlock()
            if first {
                NSLog("[ZControl] alicehub host op=sendInput(%d) code=%d not delivered", op, code)
            }
        }
        return code
    }

    // MARK: - Game actions

    func requestReturnToTitle() -> Int32 { notWired("requestReturnToTitle") }

    func exitGame() -> Int32 {
        NSLog("[ZControl] alicehub host op=exitGame")
        alicehub_ios_request_quit()
        return 0
    }

    /// AliceSoft's skip is a held Ctrl (`#W2560`): the engine bridge delivers the key event, so this is press on /
    /// release off. A failure here is the host's own (`-2` = the engine cannot take input right now).
    func fastForward(_ on: Bool) -> Int32 {
        let code = sendKey(0x11, pressed: on)
        NSLog("[ZControl] alicehub host op=fastForward on=%d code=%d", on ? 1 : 0, code)
        return code
    }

    func screenshot() -> Int32 { notWired("screenshot") }

    // MARK: - Values

    func readGlobalInts(_ addrs: UnsafePointer<Int32>!, _ count: Int32,
                        _ out: UnsafeMutablePointer<Int64>!) -> Int32 { notWired("readGlobalInts") }

    func writeGlobalInt(_ addr: Int32, _ value: Int64) -> Int32 { notWired("writeGlobalInt") }

    /// One speed entry for both engines (#W2563): the bridge picks the running engine and answers with the value it
    /// actually holds, so a clamped request is visible instead of silently ignored. `-2` = no engine selected yet.
    func setSpeed(_ speed: Float) -> Int32 {
        let pct = Int32((speed * 100).rounded())
        let actual = alicehub_zcontrol_set_game_speed(pct)
        NSLog("[ZControl] alicehub host op=setSpeed request=%d actual=%d", pct, actual)
        return actual >= 0 ? 0 : actual
    }

    func gameSpeed() -> Int32 {
        let actual = alicehub_zcontrol_get_game_speed()
        if actual < 0 { NSLog("[ZControl] alicehub host op=gameSpeed unavailable code=%d", actual) }
        return actual
    }

    // MARK: - The pages' own data (W2547)

    /// The gamepad page's JSON goes to the engine bridge, which turns it into the engine's pad configuration.
    func applyGamepadJSON(_ json: String) -> Int32 {
        let code = json.withCString { alicehub_zcontrol_apply_gamepad_json($0) }
        NSLog("[ZControl] alicehub host op=applyGamepadJSON bytes=%d code=%d", json.utf8.count, code)
        return code
    }

    /// Why there are no rows.
    func modifierStatus() -> ZModifierStatus {
        let gameID = String(cString: modifier_api_current_game())
        if gameID.isEmpty {
            NSLog("[ZControl] modifier status=engine-not-ready (the engine reports no game yet)")
            return .engineNotReady
        }
        guard let game = ModifierBridge.currentGame() else {
            NSLog("[ZControl] modifier status=no-field-table game=%@", gameID)
            return .noFieldTable
        }
        let panel = ModifierGamePanel.all.first { $0.game.id == game.id }
        if panel == nil, game.locks.isEmpty {
            NSLog("[ZControl] modifier status=no-field-table game=%@", game.id)
            return .noFieldTable
        }
        NSLog("[ZControl] modifier status=ready game=%@", game.id)
        return .ready
    }

    /// AliceHub's own modifier, as rows: the panel's resource fields with their live values, then the lock bits.
    /// Ids are AliceHub's (`field:<id>` and `lock:<bit>`), never renamed, so a change can be routed back exactly.
    func modifierFields() -> [ZModifierField] {
        guard let game = ModifierBridge.currentGame() else { return [] }
        let state = ModifierBridge.liveState()
        let mask = ModifierBridge.lockMask(gameID: game.id)
        let panel = ModifierGamePanel.all.first { $0.game.id == game.id }
        var rows: [ZModifierField] = (panel?.resources ?? []).map { field in
            ZModifierField(id: "field:" + field.id, title: field.title,
                           value: Int64(ModifierBridge.integer(state[field.stateKey]) ?? 0), locked: false)
        }
        rows += game.locks.map { lock in
            ZModifierField(id: "lock:\(lock.bit)", title: lock.title,
                           value: (mask & lock.bit) != 0 ? 1 : 0, locked: true)
        }
        NSLog("[ZControl] alicehub host op=modifierFields game=%@ rows=%d", game.id, rows.count)
        return rows
    }

    func modifierApply(_ changes: [String: Any]) -> Int32 {
        guard let game = ModifierBridge.currentGame() else { return notWired("modifierApply") }
        let panel = ModifierGamePanel.all.first { $0.game.id == game.id }
        var stateKeys: [String: String] = [:]
        for field in panel?.resources ?? [] { stateKeys[field.id] = field.stateKey }
        var payload: [String: Any] = [:]
        var mask = ModifierBridge.lockMask(gameID: game.id)
        let original = mask
        for (id, raw) in changes {
            let value = Int64((raw as? Int64) ?? Int64((raw as? Int) ?? 0))
            if id.hasPrefix("lock:"), let bit = Int32(id.dropFirst(5)) {
                if value != 0 { mask |= bit } else { mask &= ~bit }
            } else if id.hasPrefix("field:") {
                if let key = stateKeys[String(id.dropFirst(6))] { payload[key] = Int(value) }
            }
        }
        if !payload.isEmpty { ModifierBridge.send(payload) }
        if mask != original { ModifierBridge.setLockMask(gameID: game.id, mask) }
        NSLog("[ZControl] alicehub host op=modifierApply fields=%d mask=%d", payload.count, mask)
        return 0
    }
}
