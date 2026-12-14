import UIKit

/// Installs the portable control layer on top of AliceHub's window.
///
/// The overlay is a plain `UIView` added above the game view and nothing else: **no child view controller is created and
/// no parent/child containment is set up** — the Aether port crashed exactly there (a plain container cannot take a child
/// controller that way), so this host keeps the view tree flat. The window's root controller is handed to the overlay
/// only as the presenter for its alerts and pickers.
@objc final class ZControlOverlayHost: NSObject {
    private weak var window: UIWindow?
    private weak var presenter: UIViewController?
    private var overlay: ZControlOverlay?
    private var engine: ZEngineHostAliceHub?
    /// Strong on purpose (#W2573): `ZControlOverlay` keeps its runtime weak, as the hub does, so without this the object
    /// is released the moment the initialiser returns and skip, right click and screenshot all become silent no-ops.
    private let runtime = ZHostRuntime()
    private var link: CADisplayLink?
    /// The installed host. The display link retains it too, but an explicit reference says so.
    private(set) static var installed: ZControlOverlayHost?

    /// Installs the overlay with the default session id. 0 = installed, -1 = no window to install into.
    @objc(installInWindow:)
    @discardableResult
    func install(in window: UIWindow) -> Int32 {
        install(in: window, sessionID: "alicehub")
    }

    /// Installs the overlay for one game session; 0 = installed, -1 = already installed or no root controller.
    @discardableResult
    func install(in window: UIWindow, sessionID: String) -> Int32 {
        guard overlay == nil else { return -1 }
        guard let root = window.rootViewController else {
            NSLog("[ZControl] install failed reason=no-root-controller")
            return -1
        }

        let engine = ZEngineHostAliceHub(window: window)
        ZHost.delegate = engine
        self.engine = engine

        let control = ZControlOverlay(host: root,
                                      session: ZGameSession(id: sessionID, title: "AliceHub"),
                                      runtime: runtime)
        control.frame = window.bounds
        control.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(control)

        self.window = window
        self.presenter = root
        self.overlay = control

        // One tick per frame, exactly like the hub's engine callback: the overlay reads the movie flag from it.
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link

        ZControlOverlayHost.installed = self
        let code = alicehub_zcontrol_install()
        NSLog("[ZControl] overlay installed session=%@ code=%d", sessionID, code)
        return 0
    }

    /// Removes the overlay and stops the tick. Safe to call when nothing is installed.
    @objc func uninstall() {
        link?.invalidate()
        link = nil
        overlay?.removeFromSuperview()
        overlay = nil
        if let engine, ZHost.delegate === engine { ZHost.delegate = nil }
        engine = nil
        presenter = nil
        window = nil
        if ZControlOverlayHost.installed === self { ZControlOverlayHost.installed = nil }
        NSLog("[ZControl] overlay uninstalled")
    }

    @objc private func tick() {
        overlay?.tick()
    }

    /// The engine's cursor for this frame (#W2567): the pad layer's callback already carries it.
    func noteCursor(x: Double, y: Double, visible: Bool) {
        engine?.noteCursor(x: x, y: y, visible: visible)
    }
}
