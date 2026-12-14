import CoreGraphics
import Foundation

/// Where the engine's own cursor is, normalised to the picture (0…1), and whether it should be drawn at all.
struct ZCursorState {
    var x: Double
    var y: Double
    var visible: Bool
}

/// Everything the control layer may ask of the host. The list is the hub's own capability surface (its engine calls
/// and iOS bridge, collapsed into one protocol): the overlay drives the pointer, keys and mouse, reads and writes game
/// globals for the modifier page, and freezes the presentation while a card page is open.
///
/// A host that cannot serve one of these returns a negative code; the stub does that and logs the operation once.
protocol ZEngineHost: AnyObject {
    // MARK: - Presentation

    /// Freeze (`true`) or resume (`false`) the presentation of new frames: the game keeps simulating and its audio keeps
    /// playing, only the picture stops changing.
    func setPresentHold(_ on: Bool) -> Int32
    /// Whether a modal movie is playing: the overlay steps aside while one is.
    func isModalMoviePlaying() -> Bool
    /// The engine's own step counter, for the heartbeat. Negative when unknown.
    func stepCount() -> Int64
    /// The game canvas in pixels: the pointer's coordinate space.
    func canvasSize() -> CGSize

    // MARK: - Input

    /// A virtual key by its PC code (27 = Esc), pressed or released.
    func sendKey(_ vk: Int32, pressed: Bool) -> Int32
    /// A mouse button by index (0 left, 1 right), pressed or released at the host's pointer.
    func sendMouseButton(_ button: Int32, pressed: Bool) -> Int32
    /// Moves the host's pointer by a relative delta, in canvas pixels.
    func sendMouseMove(_ dx: Int32, _ dy: Int32) -> Int32
    /// Puts the host's pointer at an absolute canvas point: the only way to aim without drift.
    func sendPointer(_ x: Int32, _ y: Int32) -> Int32
    /// Lifts every key and button the layer has pressed.
    func cancelInput() -> Int32
    /// The engine's own cursor (#W2565): the layer only draws it, it never moves it.
    func cursorState() -> ZCursorState
    /// The picture's rectangle on screen, in window points. Used only to tell "on the game" from "on the bars".
    func canvasRect() -> CGRect?
    /// A wheel delta: +120 is one notch up, -120 one notch down.
    func sendMouseWheel(_ delta: Int32) -> Int32
    /// Tells the host the overlay is driving the pointer (its own cursor may step aside).
    func setCursorMode(_ on: Bool) -> Int32

    // MARK: - Game actions

    func requestReturnToTitle() -> Int32
    func exitGame() -> Int32
    /// The host's fast-forward latch: `true`/`false` is the state we ask for, the host decides what it means.
    func fastForward(_ on: Bool) -> Int32
    /// Saves a screenshot wherever the host saves screenshots. 0 on success.
    func screenshot() -> Int32

    // MARK: - Values (the modifier page)

    /// One batch read of game globals. `Int64.min` in an output slot means "not read", the sentinel the page expects.
    func readGlobalInts(_ addrs: UnsafePointer<Int32>!, _ count: Int32,
                        _ out: UnsafeMutablePointer<Int64>!) -> Int32
    func writeGlobalInt(_ addr: Int32, _ value: Int64) -> Int32
    /// The game's speed multiplier (0.5 … 8).
    func setSpeed(_ speed: Float) -> Int32
    /// The speed the engine actually holds, in percent (50 … 800); negative when it cannot say.
    func gameSpeed() -> Int32

    // MARK: - The pages' own data (W2547)

    /// One JSON object the gamepad page produced; the host translates it into its engine's pad configuration.
    func applyGamepadJSON(_ json: String) -> Int32
    /// The modifier rows the host exposes for the running game: its own ids, values and locks.
    func modifierFields() -> [ZModifierField]
    /// Why `modifierFields()` is empty, when it is: no field table for this game, or the engine is not ready yet.
    func modifierStatus() -> ZModifierStatus
    /// Applies changed rows, keyed by the ids `modifierFields()` returned.
    func modifierApply(_ changes: [String: Any]) -> Int32
}

/// Where the module finds its host. Unset means the stub, which is how the demo and the static checks run.
enum ZHost {
    /// Weak on purpose: the host owns the overlay, not the other way round.
    static weak var delegate: ZEngineHost?

    static var engine: ZEngineHost { delegate ?? ZEngineHostStub.shared }

    static var isStubbed: Bool { delegate == nil }
}

/// Answers every call with "not supported" and logs the operation once, so a bare host still runs the whole UI and a
/// device log says exactly which capability is missing (never a crash, never a silent no-op).
final class ZEngineHostStub: ZEngineHost {
    static let shared = ZEngineHostStub()

    private var reported: Set<String> = []
    private let lock = NSLock()

    private init() {}

    private func unsupported(_ op: String) -> Int32 {
        lock.lock()
        let first = reported.insert(op).inserted
        lock.unlock()
        if first { NSLog("[ZControl] engine host unsupported op=%@", op) }
        return -1
    }

    func setPresentHold(_ on: Bool) -> Int32 { unsupported(on ? "setPresentHold(1)" : "setPresentHold(0)") }
    func isModalMoviePlaying() -> Bool { false }
    func stepCount() -> Int64 { Int64(unsupported("stepCount")) }
    func canvasSize() -> CGSize { CGSize(width: 1, height: 1) }

    func sendKey(_ vk: Int32, pressed: Bool) -> Int32 { unsupported("sendKey") }
    func sendMouseButton(_ button: Int32, pressed: Bool) -> Int32 { unsupported("sendMouseButton") }
    func sendMouseMove(_ dx: Int32, _ dy: Int32) -> Int32 { unsupported("sendMouseMove") }
    func sendPointer(_ x: Int32, _ y: Int32) -> Int32 { unsupported("sendPointer") }
    func cancelInput() -> Int32 { unsupported("cancelInput") }
    func cursorState() -> ZCursorState { ZCursorState(x: 0.5, y: 0.5, visible: false) }
    func canvasRect() -> CGRect? { nil }
    func sendMouseWheel(_ delta: Int32) -> Int32 { unsupported("sendMouseWheel") }
    func setCursorMode(_ on: Bool) -> Int32 { unsupported(on ? "setCursorMode(1)" : "setCursorMode(0)") }

    func requestReturnToTitle() -> Int32 { unsupported("requestReturnToTitle") }
    func exitGame() -> Int32 { unsupported("exitGame") }
    func fastForward(_ on: Bool) -> Int32 { unsupported(on ? "fastForward(1)" : "fastForward(0)") }
    func screenshot() -> Int32 { unsupported("screenshot") }

    func readGlobalInts(_ addrs: UnsafePointer<Int32>!, _ count: Int32,
                        _ out: UnsafeMutablePointer<Int64>!) -> Int32 { unsupported("readGlobalInts") }
    func writeGlobalInt(_ addr: Int32, _ value: Int64) -> Int32 { unsupported("writeGlobalInt") }
    func setSpeed(_ speed: Float) -> Int32 { unsupported("setSpeed") }
    func gameSpeed() -> Int32 { unsupported("gameSpeed") }

    func applyGamepadJSON(_ json: String) -> Int32 { unsupported("applyGamepadJSON") }
    func modifierFields() -> [ZModifierField] { [] }
    func modifierStatus() -> ZModifierStatus { .engineNotReady }
    func modifierApply(_ changes: [String: Any]) -> Int32 { unsupported("modifierApply") }
}
