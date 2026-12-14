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

    /// The movie flag comes from AliceHub's own frame callback (`alicehub_ios_gamepad_frame` carries it); wiring it is
    /// the next round's job, so the overlay never steps aside for a movie yet.
    func isModalMoviePlaying() -> Bool { false }

    func stepCount() -> Int64 { Int64(notWired("stepCount")) }

    func canvasSize() -> CGSize {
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

    func fastForward(_ on: Bool) -> Int32 { notWired(on ? "fastForward(1)" : "fastForward(0)") }

    func screenshot() -> Int32 { notWired("screenshot") }

    // MARK: - Values

    func readGlobalInts(_ addrs: UnsafePointer<Int32>!, _ count: Int32,
                        _ out: UnsafeMutablePointer<Int64>!) -> Int32 { notWired("readGlobalInts") }

    func writeGlobalInt(_ addr: Int32, _ value: Int64) -> Int32 { notWired("writeGlobalInt") }

    func setSpeed(_ speed: Float) -> Int32 { notWired("setSpeed") }
}
