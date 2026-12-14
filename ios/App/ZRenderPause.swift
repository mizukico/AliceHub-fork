import Foundation

/// Freezes the engine's presentation for the two card pages, and only for them (#W2118).
///
/// The user's call on 2026-12-10: a *control panel* that pauses the game defeats its purpose — you open it to look at the
/// picture and drive the game. The modifier page and the gamepad page are different: you do not watch the game through
/// them, so the engine keeps its last frame while one is open.
///
/// Reference counted on the card path: two cards open at once resume only when the last one closes. The panel path does
/// nothing and says so once, so a device log still shows why nothing was paused.
enum ZRenderPause {
    private static var cardDepth = 0
    private static var panelSkippedLogged = false

    static func begin(reason: String) {
        if reason == "card" {
            cardDepth += 1
            if cardDepth == 1 { _ = ZHost.engine.setPresentHold(true) }
            NSLog("[ZControl] render pause=1 surfaces=%d reason=card", cardDepth)
            return
        }
        if !panelSkippedLogged {
            panelSkippedLogged = true
            NSLog("[ZControl] render pause skipped reason=panel (user: no pause)")
        }
    }

    static func end(reason: String) {
        guard reason == "card", cardDepth > 0 else { return }
        cardDepth -= 1
        if cardDepth == 0 { _ = ZHost.engine.setPresentHold(false) }
        NSLog("[ZControl] render pause=0 surfaces=%d reason=card", cardDepth)
    }
}
