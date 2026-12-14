import CryptoKit
import PDFKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WebKit

// MARK: - What the guide can show

enum ZGuideSource: Equatable {
    case images([URL])
    case pdf(URL)
    case text(URL)
    case web(URL)

    /// The same source with every file URL copied into the app's Documents (see `ZGuideView.persistDocument`).
    static func persisted(_ source: ZGuideSource, by view: ZGuideView) -> ZGuideSource {
        switch source {
        case .images(let urls): return .images(urls.map { view.persistDocument($0) })
        case .pdf(let url): return .pdf(view.persistDocument(url))
        case .text(let url): return .text(view.persistDocument(url))
        case .web: return source
        }
    }

    /// The key a reading position is remembered under.
    var documentKey: String {
        switch self {
        case .images(let urls): return "img:" + urls.map(\.absoluteString).joined(separator: "|")
        case .pdf(let url): return "pdf:" + url.absoluteString
        case .text(let url): return "txt:" + url.absoluteString
        case .web(let url): return "web:" + url.absoluteString
        }
    }

    var title: String {
        switch self {
        case .images(let urls): return urls.count > 1 ? "攻略 · \(urls.count) 张图" : "攻略 · 图片"
        case .pdf: return "攻略 · PDF"
        case .text: return "攻略 · 文本"
        case .web: return "攻略 · 网页"
        }
    }
}

/// A remembered place inside one document: page, scroll ratio (0…1) and image zoom, so shrinking and reopening shows
/// exactly the same view (#W333 ⑧).
struct ZGuidePosition {
    var page: Int
    var ratio: CGFloat
    var zoom: CGFloat

    static let start = ZGuidePosition(page: 0, ratio: 0, zoom: 1)

    var text: String {
        "p=\(page);r=\(String(format: "%.4f", ratio));z=\(String(format: "%.3f", zoom))"
    }

    static func parse(_ text: String?) -> ZGuidePosition {
        guard let text else { return .start }
        var page = 0
        var ratio: CGFloat = 0
        var zoom: CGFloat = 1
        for part in text.split(separator: ";") {
            let halves = part.split(separator: "=", maxSplits: 1)
            guard halves.count == 2 else { continue }
            let name = String(halves[0])
            let value = String(halves[1])
            if name == "p", let number = Int(value) { page = max(0, number) }
            if name == "r", let number = Double(value) { ratio = CGFloat(min(1, max(0, number))) }
            if name == "z", let number = Double(value) { zoom = CGFloat(min(4, max(1, number))) }
        }
        return ZGuidePosition(page: page, ratio: ratio, zoom: zoom)
    }
}

// MARK: - The guide guideWindow, its capsule and its memory

/// The in-game guide (#W270): a draggable/resizable floating guideWindow (A) that can widen into a side panel (B), a capsule
/// it collapses into (tap reopens at the same place, long-press offers 关闭攻略), and the four renderers the plan asks
/// for — a long-strip image reader, a PDFKit page flipper, a TXT reader with codepage detection, and a WKWebView that
/// refuses anything but https.
final class ZGuideView: UIView {
    private weak var host: UIViewController?
    private let gameID: String
    /// The control bar's docked edge: the capsule defaults to the opposite side.
    private var barEdge: ZEdge = .right
    private let defaults = UserDefaults.standard

    private(set) var source: ZGuideSource?
    /// The open document. Collapsing the window only hides it; the session (source + place) survives until 关闭攻略.
    private var session: ZGuideSource?
    private var position = ZGuidePosition.start
    /// What the guide is showing, for the self-test probe (#W515 hook 1).
    var debugKind: String {
        switch source {
        case .images: return "images"
        case .pdf: return "pdf"
        case .text: return "text"
        case .web: return "web"
        case .none: return "none"
        }
    }
    var debugImageLoaded: Bool { imageScroll?.subviews.contains { $0 is UIImageView } ?? false }

    // Chrome
    // The guide keeps the deeper glass on purpose: it is a small window over the picture (#W588 3).
    private let guideWindow = ZGlass.make(style: .systemChromeMaterialDark, tint: ZGlass.capsuleTint)
    private let titleLabel = UILabel()
    private let body = UIView()
    private let footer = UILabel()
    private let hint = UILabel()
    private let resizeHandle = UIView()
    private var header: UIView!

    // Content
    private var imageScroll: UIScrollView?
    private var imageUrls: [URL] = []
    private var imageIndex = 0
    private var pdfScroll: ZPDFScrollView?
    private var pdfDocument: PDFDocument?
    private var textScroll: UIScrollView?
    private var textLabel: UILabel?
    private var webView: WKWebView?
    private var pageIndicator = 0
    private var textSize = 17

    // Memory keys
    private var frameKey: String { "zguide.frame.\(gameID)" }
    private var recentKey: String { "zguide.recent.\(gameID)" }
    private var capsuleKey: String { "zguide.capsule.\(gameID)" }
    /// A stable key: SHA-256 of the document identity survives relaunches (`hashValue` does not).
    private func positionKey(_ doc: String) -> String {
        let digest = SHA256.hash(data: Data(doc.utf8))
        return "zguide.pos." + digest.map { String(format: "%02x", $0) }.joined().prefix(32)
    }

    // Capsule
    private var capsule: ZGlassButton?
    private var capsuleOrigin = CGPoint.zero
    private var capsuleMenu: UIView?

    init(host: UIViewController, gameID: String, barEdge: ZEdge = .right) {
        self.host = host
        self.gameID = gameID
        self.barEdge = barEdge
        super.init(frame: host.view.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backgroundColor = .clear
        isUserInteractionEnabled = false
        buildWindow()
        buildCapsule()
    }

    required init?(coder: NSCoder) { nil }

    private var safeBounds: CGRect { bounds.inset(by: safeAreaInsets) }

    /// The screen itself, in this view's coordinates: the window and the capsule dock to it, not to the safe area.
    private var physicalBounds: CGRect {
        guard let window else { return bounds }
        return window.convert(window.bounds, to: self)
    }

    // MARK: - Window chrome

    private func buildWindow() {
        guideWindow.isHidden = true
        guideWindow.isUserInteractionEnabled = true
        ZGlass.frame(guideWindow, radius: ZControlSpec.guideWindowRadius)
        addSubview(guideWindow)

        // The app can be torn down and rebuilt while it is in the background, so the session is not trusted across it:
        // on return the document is loaded again from the URL that was remembered (#W360 B9).
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground),
                                               name: UIApplication.didEnterBackgroundNotification, object: nil)

        header = UIView()
        header.isUserInteractionEnabled = true
        header.translatesAutoresizingMaskIntoConstraints = false
        guideWindow.contentView.addSubview(header)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: guideWindow.contentView.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: guideWindow.contentView.trailingAnchor),
            header.topAnchor.constraint(equalTo: guideWindow.contentView.topAnchor),
            header.heightAnchor.constraint(equalToConstant: ZControlSpec.guideHeaderHeight)
        ])

        titleLabel.text = ZHubLanguage.text("Guide")
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: ZControlSpec.pt(15), weight: .semibold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: ZControlSpec.pt(14)),
            titleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor)
        ])

        configureHeaderButtons()

        body.translatesAutoresizingMaskIntoConstraints = false
        body.clipsToBounds = true
        guideWindow.contentView.addSubview(body)
        footer.textColor = UIColor(white: 1, alpha: 0.62)
        footer.font = .systemFont(ofSize: ZControlSpec.pt(11))
        footer.translatesAutoresizingMaskIntoConstraints = false
        guideWindow.contentView.addSubview(footer)
        hint.textColor = UIColor(white: 1, alpha: 0.62)
        hint.font = .systemFont(ofSize: ZControlSpec.pt(11))
        hint.translatesAutoresizingMaskIntoConstraints = false
        guideWindow.contentView.addSubview(hint)
        hint.text = ZHubLanguage.text("Double tap to fit · pinch to zoom · outside taps still reach the game")

        NSLayoutConstraint.activate([
            body.leadingAnchor.constraint(equalTo: guideWindow.contentView.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: guideWindow.contentView.trailingAnchor),
            body.topAnchor.constraint(equalTo: header.bottomAnchor),
            body.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -2),
            footer.leadingAnchor.constraint(equalTo: guideWindow.contentView.leadingAnchor, constant: ZControlSpec.pt(14)),
            footer.bottomAnchor.constraint(equalTo: guideWindow.contentView.bottomAnchor, constant: -8),
            footer.heightAnchor.constraint(equalToConstant: 16),
            hint.trailingAnchor.constraint(equalTo: guideWindow.contentView.trailingAnchor, constant: -14),
            hint.centerYAnchor.constraint(equalTo: footer.centerYAnchor)
        ])

        // Drag by the header, resize by the bottom-right corner.
        let drag = UIPanGestureRecognizer(target: self, action: #selector(onDrag(_:)))
        header.addGestureRecognizer(drag)
        let grip = UIPanGestureRecognizer(target: self, action: #selector(onResize(_:)))
        ZGlass.frame(resizeHandle, radius: 6)
        resizeHandle.backgroundColor = .clear
        let gripDot = UIView()
        gripDot.backgroundColor = UIColor(white: 1, alpha: 0.25)
        gripDot.layer.cornerRadius = 5
        gripDot.translatesAutoresizingMaskIntoConstraints = false
        resizeHandle.addSubview(gripDot)
        NSLayoutConstraint.activate([
            gripDot.widthAnchor.constraint(equalToConstant: 10),
            gripDot.heightAnchor.constraint(equalToConstant: 10),
            gripDot.centerXAnchor.constraint(equalTo: resizeHandle.centerXAnchor),
            gripDot.centerYAnchor.constraint(equalTo: resizeHandle.centerYAnchor)
        ])
        resizeHandle.translatesAutoresizingMaskIntoConstraints = false
        guideWindow.contentView.addSubview(resizeHandle)
        NSLayoutConstraint.activate([
            resizeHandle.widthAnchor.constraint(equalToConstant: 44),
            resizeHandle.heightAnchor.constraint(equalToConstant: 44),
            resizeHandle.trailingAnchor.constraint(equalTo: guideWindow.contentView.trailingAnchor, constant: -10),
            resizeHandle.bottomAnchor.constraint(equalTo: guideWindow.contentView.bottomAnchor, constant: -26)
        ])
        resizeHandle.addGestureRecognizer(grip)
    }

    /// Rebuilds the header button(s). There is a single form now (the floating window), so this only has to run when the
    /// header is (re)created.
    private func configureHeaderButtons() {
        for view in header.subviews where view is UIButton { view.removeFromSuperview() }
        var trailing = header.trailingAnchor
        // Only one button: collapse into the capsule. There is no close button here on purpose — closing the guide is
        // the capsule's long-press menu (#W333 ⑥), and the side form is gone.
        for (id, symbol, action) in [
            ("guide-collapse", "minus", #selector(collapseToCapsule))
        ] as [(String, String, Selector)] {
            let button = iconButton(symbol, action: action)
            button.accessibilityIdentifier = id
            header.addSubview(button)
            NSLayoutConstraint.activate([
                button.trailingAnchor.constraint(equalTo: trailing, constant: -ZControlSpec.pt(8)),
                button.centerYAnchor.constraint(equalTo: header.centerYAnchor),
                button.widthAnchor.constraint(equalToConstant: 44),
                button.heightAnchor.constraint(equalToConstant: 44)
            ])
            trailing = button.leadingAnchor
        }
    }

    private func iconButton(_ symbol: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: symbol,
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)),
                        for: .normal)
        button.tintColor = .white
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    // MARK: - Open / close / collapse

    /// Shows the guide on a source; the guideWindow comes back where this game last had it.
    /// The overlay tells the guide where the control bar sits (the capsule dodges it).
    func setBarEdge(_ edge: ZEdge) { barEdge = edge }

    func open(_ source: ZGuideSource) {
        let persisted = ZGuideSource.persisted(source, by: self)
        self.source = persisted
        self.session = persisted
        remember(source)
        showWindow()
        logOpen(persisted)
        renderWhenSized(persisted)
    }

    /// One line per open, before the body is laid out: acceptance can see which branch a file took (the self-test's
    /// sample.pdf must come out as `kind=pdf`) and how many pages it has, instead of guessing from the screen. The count
    /// opens the catalogue only — no new state, and the renderer opens its own document.
    private func logOpen(_ source: ZGuideSource) {
        switch source {
        case .pdf(let url):
            NSLog("[ZGuide] open kind=pdf url=%@ pageCount=%d", url.path,
                  PDFDocument(url: url)?.pageCount ?? -1)
        case .images(let urls):
            NSLog("[ZGuide] open kind=images url=%@ pageCount=%d", urls.first?.path ?? "nil", urls.count)
        case .text(let url):
            NSLog("[ZGuide] open kind=text url=%@ pageCount=1", url.path)
        case .web(let url):
            NSLog("[ZGuide] open kind=web url=%@ pageCount=1", url.absoluteString)
        }
    }

    /// Reopens the window on the document the guide already had. The control layer's guide entry uses this so a second
    /// tap goes back to the last page instead of asking for a file again (2026-12-07).
    @discardableResult
    func reopenLastDocument() -> Bool {
        guard let session else { return false }
        showWindow()
        renderWhenSized(session)
        return true
    }

    /// Renders once the body actually has a size. The window is laid out right after being unhidden, so a single
    /// immediate render could see a zero-width body and leave the guide blank — the root of the "reopen shows nothing"
    /// reports. Bounded retries instead of one `async`.
    private func renderWhenSized(_ source: ZGuideSource, attempt: Int = 0) {
        body.layoutIfNeeded()
        if body.bounds.width > 1 || attempt >= 60 {
            render(source)
            restorePosition()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { [weak self] in
            self?.renderWhenSized(source, attempt: attempt + 1)
        }
    }

    /// Called just before the window is shown (a source was picked, or the capsule was tapped): the control layer
    /// collapses its own chrome first, so two surfaces never share the screen (#W2130).
    var onWillShow: (() -> Void)?

    private func showWindow() {
        onWillShow?()
        capsule?.removeFromSuperview()
        capsule = nil
        hideCapsuleMenu()
        guideWindow.isHidden = false
        isUserInteractionEnabled = true
        layoutWindow()
        configureHeaderButtons()
        playHint()
        logCapsule(step: "window")
    }

    /// Whether the capsule is in the tree right now, logged at every transition (`showWindow`, `showCapsule`,
    /// `closeGuide`). The capsule exists only after the guide is collapsed, so acceptance reads this line instead of
    /// concluding from a missing element that the document never opened.
    private func logCapsule(step: String) {
        guard let capsule else {
            NSLog("[ZGuide] capsule exists=no frame=null ax=none step=%@", step)
            return
        }
        NSLog("[ZGuide] capsule exists=yes frame=%@ ax=%@ hidden=%@ step=%@",
              NSCoder.string(for: capsule.frame),
              capsule.accessibilityIdentifier ?? "none",
              capsule.isHidden ? "yes" : "no",
              step)
    }

    private func layoutWindow() {
        let safe = safeBounds
        guideWindow.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner,
                                      .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        ZGlass.frame(guideWindow, radius: 22)
        if let stored = defaults.string(forKey: frameKey), let frame = parseFrame(stored, safe: safe) {
            guideWindow.frame = frame
        } else {
            let physical = physicalBounds
            let width = min(ZControlSpec.metrics.pt(520), physical.width - ZControlSpec.pt(40))
            let height = min(ZControlSpec.metrics.pt(420), physical.height - ZControlSpec.pt(40))
            guideWindow.frame = CGRect(x: physical.minX + ZControlSpec.pt(120),
                                       y: physical.minY + ZControlSpec.pt(120),
                                       width: width, height: height)
        }
    }

    /// Collapsing keeps everything: the capsule reopens the same document at the same place.
    @objc private func collapseToCapsule() {
        saveFrame()
        savePosition()
        guideWindow.isHidden = true
        showCapsule()
        hint.isHidden = true
    }

    @objc private func expandToFloating() {
        configureHeaderButtons()
        layoutWindow()
        saveFrame()
        if let session { renderWhenSized(session) }
    }

        @objc private func closeGuide() {
        savePosition()
        guideWindow.isHidden = true
        isUserInteractionEnabled = false
        hideCapsuleMenu()
        capsule?.removeFromSuperview()
        capsule = nil
        source = nil
        session = nil
        logCapsule(step: "close")
    }

    /// The capsule that stands for the collapsed guide.
    private func buildCapsule() {}

    private func showCapsule() {
        guard capsule == nil else {
            capsule?.isHidden = false
            logCapsule(step: "show-again")
            return
        }
        let button = ZGlassButton(symbol: "book.closed.fill", label: ZHubLanguage.text("Guide"))
        button.hitBand = 44
        button.accessibilityIdentifier = "zguide.capsule"
        // Default on the side the control bar is not on (the overlay hands its docked edge in through `barEdge`), at the
        // prototype's place: (11.2, 215) pt on a 874 x 402 screen.
        let physical = physicalBounds
        let origin = ZControlSpec.metrics.capsuleOrigin(barOnLeft: barEdge == .left,
                                                        screenWidth: physical.width,
                                                        screenHeight: physical.height)
        button.frame = CGRect(x: physical.minX + origin.x, y: physical.minY + origin.y,
                              width: ZControlSpec.guideCapsuleWidth, height: ZControlSpec.guideCapsuleHeight)
        button.layer.cornerRadius = ZControlSpec.guideCapsuleRadius
        button.addTarget(self, action: #selector(capsuleTapped), for: .touchUpInside)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(capsuleHeld(_:)))
        hold.minimumPressDuration = 0.5
        button.addGestureRecognizer(hold)
        let drag = UIPanGestureRecognizer(target: self, action: #selector(capsuleDragged(_:)))
        button.addGestureRecognizer(drag)
        if let stored = defaults.string(forKey: capsuleKey), let origin = parsePoint(stored, safe: physicalBounds) {
            // A place saved under the old 32.4 x 53.6 size would now hang off the edge: the same clamp answers it.
            button.frame.origin = capsulePlacedOrigin(origin, size: button.bounds.size)
        }
        capsuleOrigin = button.frame.origin
        addSubview(button)
        capsule = button
        isUserInteractionEnabled = true
        logCapsule(step: "collapse")
    }

    @objc private func capsuleTapped() {
        NSLog("[ZGuide] capsule tapped")
        showWindow()
        if let session {
            if case .images(let urls) = session, let first = urls.first {
                verifyDocument(first)
            }
            renderWhenSized(session)
        }
        showCapsuleMenu(false)
    }

    @objc private func capsuleHeld(_ recognizer: UILongPressGestureRecognizer) {
        // Logged because the capsule's tap, hold and pan all live on the same button: a synthetic drag that ends up as
        // one of the other two would otherwise look exactly like "the capsule cannot be dragged".
        NSLog("[ZGuide] capsule hold state=%ld", recognizer.state.rawValue)
        guard recognizer.state == .began else { return }
        toggleCapsuleMenu()
    }

    @objc private func capsuleDragged(_ recognizer: UIPanGestureRecognizer) {
        guard let capsule else { return }
        if recognizer.state == .began { capsuleOrigin = capsule.frame.origin }
        let translation = recognizer.translation(in: self)
        let target = CGPoint(x: capsuleOrigin.x + translation.x, y: capsuleOrigin.y + translation.y)
        // The collapsed-icon clamp, on every sample: the capsule used to clamp to the safe area and only on release, so
        // it could be dragged out mid-gesture and stopped short of both screen edges.
        if recognizer.state == .changed {
            capsule.frame.origin = capsulePlacedOrigin(target, size: capsule.bounds.size)
        }
        if recognizer.state == .ended || recognizer.state == .cancelled {
            capsule.frame.origin = capsulePlacedOrigin(target, size: capsule.bounds.size)
            defaults.set("\(capsule.frame.minX),\(capsule.frame.minY)", forKey: capsuleKey)
        }
        // After the move, so the frame shows what this state produced: a nonzero translation with an unchanged frame is
        // our clamp or origin, a zero translation is the input, and no line at all means the pan never recognised.
        NSLog("[ZGuide] capsule drag state=%ld translation=(%.1f,%.1f) origin=(%.1f,%.1f) frame=%@",
              recognizer.state.rawValue, translation.x, translation.y,
              capsuleOrigin.x, capsuleOrigin.y, NSCoder.string(for: capsule.frame))
    }

    /// The one place the capsule gets its position: the physical screen plus the shared floating-control clamp, so it
    /// cannot disagree with the collapsed icon.
    private func capsulePlacedOrigin(_ origin: CGPoint, size: CGSize) -> CGPoint {
        ZControlSpec.metrics.clampedFloatingOrigin(origin, size: size, screen: physicalBounds)
    }

    private func toggleCapsuleMenu() { showCapsuleMenu(capsuleMenu == nil) }

    private func showCapsuleMenu(_ show: Bool) {
        hideCapsuleMenu()
        guard show, let capsule, let source else { return }
        let menu = ZGlass.make(style: .systemMaterialLight, tint: ZGlass.capsuleTint)
        menu.layer.cornerRadius = ZControlSpec.pt(18)
        addSubview(menu)
        capsuleMenu = menu
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        menu.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: menu.contentView.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: menu.contentView.trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: menu.contentView.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: menu.contentView.bottomAnchor, constant: -8)
        ])
        let items: [(String, String, Selector)] = [
            ("关闭攻略", "xmark", #selector(closeGuide)),
            ("展开浮窗", "rectangle.expand.vertical", #selector(showFromCapsule)),
            ("切换内容", "arrow.triangle.2.circlepath", #selector(changeContent))
        ]
        for (title, symbol, action) in items {
            var config = UIButton.Configuration.plain()
            config.title = title
            config.image = UIImage(systemName: symbol,
                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium))
            config.imagePadding = 10
            config.baseForegroundColor = title == "关闭攻略" ? UIColor(red: 0.65, green: 0.13, blue: 0.13, alpha: 1) : UIColor(white: 0.07, alpha: 1)
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = .systemFont(ofSize: ZControlSpec.pt(15), weight: .medium)
                return outgoing
            }
            let button = UIButton(type: .system)
            button.configuration = config
            button.contentHorizontalAlignment = .leading
            button.translatesAutoresizingMaskIntoConstraints = false
            button.heightAnchor.constraint(equalToConstant: ZControlSpec.pt(42)).isActive = true
            button.addTarget(self, action: action, for: .touchUpInside)
            stack.addArrangedSubview(button)
        }
        let width = ZControlSpec.pt(240)
        let height = CGFloat(items.count) * ZControlSpec.pt(42) + ZControlSpec.pt(16)
        var x = capsule.frame.maxX + 10
        if x + width > safeBounds.maxX { x = capsule.frame.minX - width - 10 }
        let y = min(max(safeBounds.minY, capsule.frame.minY), max(safeBounds.minY, safeBounds.maxY - height))
        menu.frame = CGRect(x: max(safeBounds.minX, x), y: y, width: width, height: height)
        _ = source
    }

    private func hideCapsuleMenu() {
        capsuleMenu?.removeFromSuperview()
        capsuleMenu = nil
    }

    /// Reopens the floating window from the capsule (the only "open" path left, since the side form is gone).
    @objc private func showFromCapsule() {
        hideCapsuleMenu()
        showWindow()
        if let session { renderWhenSized(session) }
    }

        @objc private func changeContent() {
        hideCapsuleMenu()
        presentSourcePicker()
    }

    // MARK: - Sources

    /// 选择文件 / 输入网址 / 最近打开 — the only way content gets in (the app ships no guides).
    func presentSourcePicker() {
        guard let host else { return }
        let sheet = UIAlertController(title: ZHubLanguage.text("Guide"), message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: ZHubLanguage.text("Choose file"), style: .default) { [weak self] _ in
            self?.presentFilePicker()
        })
        sheet.addAction(UIAlertAction(title: ZHubLanguage.text("Enter URL"), style: .default) { [weak self] _ in
            self?.presentURLPrompt()
        })
        for recent in recents() {
            sheet.addAction(UIAlertAction(title: recent.title, style: .default) { [weak self] _ in
                self?.open(recent)
            })
        }
        sheet.addAction(UIAlertAction(title: ZHubLanguage.text("Cancel"), style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = self
            popover.sourceRect = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
        }
        host.present(sheet, animated: true)
    }

    private func presentFilePicker() {
        guard let host else { return }
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.image, .pdf, .plainText, .html], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = true
        host.present(picker, animated: true)
    }

    private func presentURLPrompt() {
        guard let host else { return }
        let alert = UIAlertController(title: ZHubLanguage.text("Enter URL"),
                                      message: ZHubLanguage.text("Only https is allowed"), preferredStyle: .alert)
        alert.addTextField { field in
            field.placeholder = "https://…"
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: ZHubLanguage.text("Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: ZHubLanguage.text("Open"), style: .default) { [weak self, weak alert] _ in
            let text = alert?.textFields?.first?.text ?? ""
            guard let self else { return }
            guard let url = URL(string: text), url.scheme == "https", url.host != nil else {
                self.alert(ZHubLanguage.text("Only https links are allowed"))
                return
            }
            self.open(.web(url))
        })
        host.present(alert, animated: true)
    }

    private func alert(_ message: String) {
        guard let host else { return }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: ZHubLanguage.text("OK"), style: .default))
        host.present(alert, animated: true)
    }

    private func recents() -> [ZGuideSource] {
        (defaults.array(forKey: recentKey) as? [String] ?? []).compactMap { describe in
            if describe.hasPrefix("web:") { return .web(URL(string: String(describe.dropFirst(4))) ?? URL(string: "https://example.com")!) }
            if describe.hasPrefix("pdf:") { return .pdf(URL(fileURLWithPath: String(describe.dropFirst(4)))) }
            if describe.hasPrefix("txt:") { return .text(URL(fileURLWithPath: String(describe.dropFirst(4)))) }
            if describe.hasPrefix("img:") {
                let paths = String(describe.dropFirst(4)).split(separator: "|").map(String.init)
                return .images(paths.map { URL(fileURLWithPath: $0) })
            }
            return nil
        }
    }

    private func remember(_ source: ZGuideSource) {
        let describe: String
        switch source {
        case .images(let urls): describe = "img:" + urls.map(\.path).joined(separator: "|")
        case .pdf(let url): describe = "pdf:" + url.path
        case .text(let url): describe = "txt:" + url.path
        case .web(let url): describe = "web:" + url.absoluteString
        }
        var list = defaults.array(forKey: recentKey) as? [String] ?? []
        list.removeAll { $0 == describe }
        list.insert(describe, at: 0)
        defaults.set(Array(list.prefix(5)), forKey: recentKey)
        titleLabel.text = source.title
    }

    /// Copies a picked file into Documents/ZGuide and returns the copy. `UIDocumentPicker` with `asCopy: true` hands
    /// over a file in the app's temporary directory, which iOS is free to purge — the reason an image stopped opening
    /// after the guide had been collapsed for a while (#W482 3).
    fileprivate func persistDocument(_ url: URL) -> URL {
        let fileManager = FileManager.default
        guard let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else { return url }
        let folder = documents.appendingPathComponent("ZGuide", isDirectory: true)
        try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = folder.appendingPathComponent(url.lastPathComponent)
        if fileManager.fileExists(atPath: destination.path) { return destination }
        do {
            try fileManager.copyItem(at: url, to: destination)
            return destination
        } catch {
            NSLog("[ZGuide] could not persist %@: %@", url.lastPathComponent, String(describing: error))
            return url
        }
    }

    /// Called when a document is about to be shown: makes sure the file is still there and says so when it is not.
    @discardableResult
    private func verifyDocument(_ url: URL) -> Bool {
        let exists = FileManager.default.fileExists(atPath: url.path)
        if !exists {
            NSLog("[ZGuide] document missing: %@", url.path)
            showMessage(ZHubLanguage.text("The file is no longer available. Choose it again."))
        }
        return exists
    }

    // MARK: - Rendering

    private func render(_ source: ZGuideSource) {
        clearBody()
        titleLabel.text = source.title
        switch source {
        case .images(let urls): renderImages(urls)
        case .pdf(let url): renderPDF(url)
        case .text(let url): renderText(url)
        case .web(let url): renderWeb(url)
        }
    }

    private func clearBody() {
        for view in body.subviews { view.removeFromSuperview() }
        imageScroll = nil
        pdfScroll = nil
        pdfDocument = nil
        textScroll = nil
        textLabel = nil
        webView = nil
        footer.text = ""
    }

    // Images: a long strip scrolls vertically at screen width; a swipe changes the page.
    private func renderImages(_ urls: [URL]) {
        imageUrls = urls
        let remembered = ZGuidePosition.parse(defaults.string(forKey: positionKey(ZGuideSource.images(urls).documentKey)))
        imageIndex = min(remembered.page, max(0, urls.count - 1))
        let scroll = UIScrollView()
        scroll.delegate = self
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 4
        scroll.showsVerticalScrollIndicator = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: body.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: body.bottomAnchor)
        ])
        imageScroll = scroll

        for direction: UISwipeGestureRecognizer.Direction in [.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(onImageSwipe(_:)))
            swipe.direction = direction
            scroll.addGestureRecognizer(swipe)
        }
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(onImageDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)
        layoutImage()
    }

    /// Puts the current image into the scroll view at screen width (the long strip keeps its height).
    private func layoutImage() {
        body.layoutIfNeeded()
        guard body.bounds.width > 1 else {
            DispatchQueue.main.async { [weak self] in self?.layoutImage() }
            return
        }
        guard let scroll = imageScroll, imageUrls.indices.contains(imageIndex) else {
            footer.text = ZHubLanguage.text("Image could not be opened")
            return
        }
        for view in scroll.subviews { view.removeFromSuperview() }
        let url = imageUrls[imageIndex]
        // Evaluated before the guard: a trailing closure inside a guard condition parses its brace as the else block.
        let decoded = ZTimed("image decode \(url.lastPathComponent)") { UIImage(contentsOfFile: url.path) }
        guard verifyDocument(url), let image = decoded else {
            showMessage(ZHubLanguage.text("Image could not be opened"))
            return
        }
        let width = max(1, body.bounds.width)
        let height = width * (image.size.height / max(1, image.size.width))
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.frame = CGRect(x: 0, y: 0, width: width, height: height)
        scroll.addSubview(imageView)
        scroll.contentSize = CGSize(width: width, height: height)
        scroll.zoomScale = min(max(1, position.zoom), scroll.maximumZoomScale)
        footer.text = imageUrls.count > 1 ? "\(imageIndex + 1) / \(imageUrls.count)" : ZHubLanguage.text("Scroll to read")
    }

    @objc private func onImageSwipe(_ recognizer: UISwipeGestureRecognizer) {
        guard imageUrls.count > 1 else { return }
        savePosition()
        if recognizer.direction == .left {
            imageIndex = min(imageIndex + 1, imageUrls.count - 1)
        } else {
            imageIndex = max(imageIndex - 1, 0)
        }
        layoutImage()
    }

    @objc private func onImageDoubleTap(_ recognizer: UITapGestureRecognizer) {
        guard let scroll = imageScroll else { return }
        scroll.setZoomScale(scroll.zoomScale > 1.01 ? 1 : 2, animated: true)
    }

    /// PDF: one continuous vertical column with normal inertia, lazy per-page rendering and pinch zoom (#W1142 3).
    private func renderPDF(_ url: URL) {
        // Same rule: no trailing closure inside a guard condition.
        let parsed = ZTimed("pdf parse \(url.lastPathComponent)") { PDFDocument(url: url) }
        guard let document = parsed else {
            showMessage(ZHubLanguage.text("PDF could not be opened"))
            return
        }
        let scroll = ZPDFScrollView(document: document)
        // The acceptance's proof that a PDF really went through our own column instead of a page flipper.
        NSLog("[ZGuide] pdf renderer=ZPDFScrollView pages=%d", document.pageCount)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.onScroll = { [weak self] ratio in
            guard let self else { return }
            self.position.ratio = ratio
            self.position.page = 0
        }
        body.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: body.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: body.bottomAnchor)
        ])
        pdfScroll = scroll
        pdfDocument = document
        footer.text = "\(document.pageCount) \(ZHubLanguage.text("pages"))"
        DispatchQueue.main.async { [weak self, weak scroll] in
            guard let self, let scroll else { return }
            scroll.layoutIfNeeded()
            scroll.restore(ratio: self.position.ratio)
            // "Still swipes sideways" is exactly this number: at zoom 1 the content is as wide as the view, so a
            // sideways swipe must find nothing to move; only a pinch may make hScroll=yes.
            NSLog("[ZGuide] pdfScroll content=%@ bounds=%@ zoom=%.2f hScroll=%@",
                  NSCoder.string(for: scroll.contentSize),
                  NSCoder.string(for: scroll.bounds),
                  scroll.zoomScale,
                  scroll.contentSize.width > scroll.bounds.width + 0.5 ? "yes" : "no")
        }
    }


    // TXT: codepage detection (GBK is the common case for guides), three font sizes, vertical scroll.
    private func renderText(_ url: URL) {
        guard let data = try? Data(contentsOf: url) else {
            showMessage(ZHubLanguage.text("Text could not be opened"))
            return
        }
        guard let text = ZGuideText.decode(data) else {
            showMessage(ZHubLanguage.text("Text encoding was not recognised"))
            return
        }
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: body.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: body.bottomAnchor)
        ])
        let label = UILabel()
        label.numberOfLines = 0
        label.textColor = .white
        label.font = .systemFont(ofSize: CGFloat(textSize))
        label.text = text
        label.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -10),
            label.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -28)
        ])
        textScroll = scroll
        textLabel = label
        scroll.delegate = self
        let tap = UITapGestureRecognizer(target: self, action: #selector(cycleTextSize))
        tap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(tap)
        footer.text = ZHubLanguage.text("Double tap for a bigger font")
    }

    @objc private func cycleTextSize() {
        textSize = textSize == 17 ? 21 : textSize == 21 ? 14 : 17
        textLabel?.font = .systemFont(ofSize: CGFloat(textSize))
        savePosition()
    }

    // Web: https only, and a readable message when the page fails.
    private func renderWeb(_ url: URL) {
        guard url.scheme == "https" else {
            showMessage(ZHubLanguage.text("Only https links are allowed"))
            return
        }
        let view = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        view.navigationDelegate = self
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isOpaque = false
        view.backgroundColor = .clear
        body.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            view.topAnchor.constraint(equalTo: body.topAnchor),
            view.bottomAnchor.constraint(equalTo: body.bottomAnchor)
        ])
        webView = view
        view.load(URLRequest(url: url))
        footer.text = url.absoluteString
    }

    private func showMessage(_ text: String) {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.textColor = .white
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: body.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: body.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: body.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(lessThanOrEqualTo: body.trailingAnchor, constant: -20)
        ])
    }

    @objc private func appDidEnterBackground() {
        savePosition()
    }

    @objc private func appDidBecomeActive() {
        // Only the visible window has to come back; a capsule keeps its session for the next tap.
        guard !guideWindow.isHidden, let session else { return }
        renderWhenSized(session)
    }

    // MARK: - Position and frame memory

    private func savePosition() {
        guard let source else { return }
        var ratio: CGFloat = 0
        if let scroll = imageScroll {
            position.page = imageIndex
            position.zoom = min(4, max(1, scroll.zoomScale))
            let scrollable = max(1, scroll.contentSize.height - scroll.bounds.height)
            ratio = min(1, max(0, scroll.contentOffset.y / scrollable))
        } else if let pdfScroll {
            position.page = 0
            position.zoom = min(4, max(1, pdfScroll.zoomScale))
            ratio = pdfScroll.currentRatio
        } else if let scroll = textScroll {
            let scrollable = max(1, scroll.contentSize.height - scroll.bounds.height)
            ratio = min(1, max(0, scroll.contentOffset.y / scrollable))
        } else if let webView {
            ratio = CGFloat(webView.scrollView.contentOffset.y / max(1, webView.scrollView.contentSize.height))
        }
        position.ratio = ratio
        defaults.set(position.text, forKey: positionKey(source.documentKey))
    }

    private func restorePosition() {
        guard let source else { return }
        position = ZGuidePosition.parse(defaults.string(forKey: positionKey(source.documentKey)))
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let scroll = self.imageScroll {
                scroll.layoutIfNeeded()
                if self.position.zoom > 1.01 {
                    scroll.setZoomScale(self.position.zoom, animated: false)
                }
                let scrollable = max(0, scroll.contentSize.height - scroll.bounds.height)
                scroll.setContentOffset(CGPoint(x: 0, y: scrollable * self.position.ratio), animated: false)
            } else if let pdfScroll = self.pdfScroll {
                pdfScroll.layoutIfNeeded()
                if self.position.zoom > 1.01 {
                    pdfScroll.setZoomScale(self.position.zoom, animated: false)
                }
                pdfScroll.restore(ratio: self.position.ratio)
            } else if let scroll = self.textScroll {
                scroll.layoutIfNeeded()
                let scrollable = max(0, scroll.contentSize.height - scroll.bounds.height)
                scroll.setContentOffset(CGPoint(x: 0, y: scrollable * self.position.ratio), animated: false)
            }
        }
    }

    private func saveFrame() {
        defaults.set("\(guideWindow.frame.minX),\(guideWindow.frame.minY),\(guideWindow.frame.width),\(guideWindow.frame.height)",
                     forKey: frameKey)
    }

    private func parseFrame(_ text: String, safe: CGRect) -> CGRect? {
        let parts = text.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        return CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3]).intersection(safe).isNull
            ? nil : CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    }

    private func parsePoint(_ text: String, safe: CGRect) -> CGPoint? {
        let parts = text.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 2 else { return nil }
        return CGPoint(x: parts[0], y: parts[1])
    }

    @objc private func onDrag(_ recognizer: UIPanGestureRecognizer) {
        let translation = recognizer.translation(in: self)
        if recognizer.state == .began { dragOrigin = guideWindow.frame.origin }
        if recognizer.state == .changed {
            guideWindow.frame.origin = CGPoint(x: dragOrigin.x + translation.x, y: dragOrigin.y + translation.y)
        }
        if recognizer.state == .ended || recognizer.state == .cancelled {
            // Keep at least 120 pt of the window (its whole header) reachable.
            let physical = physicalBounds
            let keep: CGFloat = 120
            guideWindow.frame.origin = CGPoint(
                x: min(max(physical.minX - guideWindow.frame.width + keep, guideWindow.frame.minX),
                       physical.maxX - keep),
                y: min(max(physical.minY, guideWindow.frame.minY),
                       max(physical.minY, physical.maxY - ZControlSpec.pt(40))))
            saveFrame()
        }
    }

    private var dragOrigin = CGPoint.zero
    private var resizeOrigin = CGSize.zero

    @objc private func onResize(_ recognizer: UIPanGestureRecognizer) {
        let translation = recognizer.translation(in: self)
        if recognizer.state == .began { resizeOrigin = guideWindow.frame.size }
        if recognizer.state == .changed {
            let width = max(200, min(safeBounds.width - 20, resizeOrigin.width + translation.x))
            let height = max(150, min(safeBounds.height - 20, resizeOrigin.height + translation.y))
            guideWindow.frame.size = CGSize(width: width, height: height)
        }
        if recognizer.state == .ended || recognizer.state == .cancelled { saveFrame() }
    }

    private func playHint() {
        hint.isHidden = false
        hint.alpha = 1
        UIView.animate(withDuration: 0.6, delay: 3.0, options: [.curveEaseInOut]) {
            self.hint.alpha = 0
        } completion: { _ in self.hint.isHidden = true }
    }

    // MARK: - Hit testing (outside taps belong to the game)

    /// For the overlay's zombie audit: the capsule is the visible form, and the window if it is still on screen.
    var isCapsule: Bool { capsule != nil && !(capsule?.isHidden ?? true) }
    var guideWindowIfVisible: UIView? { guideWindow.isHidden ? nil : guideWindow }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {        let inWindow = !guideWindow.isHidden && guideWindow.frame.contains(point)
        // The capsule is 32 pt wide but has a 44 pt band: test the band, not the bare frame.
        let inCapsule = capsule.map { !$0.isHidden && $0.point(inside: convert(point, to: $0), with: event) } ?? false
        let inMenu = capsuleMenu.map { $0.frame.contains(point) } ?? false
        guard inWindow || inCapsule || inMenu else { return nil }
        return super.hitTest(point, with: event)
    }
}

// MARK: - UIScrollViewDelegate, WKNavigationDelegate, UIDocumentPickerDelegate

extension ZGuideView: UIScrollViewDelegate {
    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        scrollView.subviews.first { $0 is UIImageView }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        if scrollView === imageScroll { savePosition() }
    }

    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        if scrollView === imageScroll { savePosition() }
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { savePosition() }
    }
}

extension ZGuideView: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showMessage(ZHubLanguage.text("The page could not be loaded"))
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showMessage(ZHubLanguage.text("The page could not be loaded"))
    }
}

extension ZGuideView: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let first = urls.first else { return }
        let images = urls.filter { ZGuideText.isImage($0) }
        if !images.isEmpty, images.count == urls.count {
            open(.images(images))
            return
        }
        switch first.pathExtension.lowercased() {
        case "pdf": open(.pdf(first))
        case "html", "htm": open(.web(first))
        default:
            if ZGuideText.isImage(first) { open(.images([first])) } else { open(.text(first)) }
        }
    }
}

// MARK: - Text decoding (UTF-8 / GBK / UTF-16)

enum ZGuideText {
    static func isImage(_ url: URL) -> Bool {
        ["png", "jpg", "jpeg", "webp", "heic", "gif"].contains(url.pathExtension.lowercased())
    }

    /// Guides are often GBK; try UTF-8, then UTF-16 (by BOM), then GBK (via CFString).
    static func decode(_ data: Data) -> String? {
        if let text = String(data: data, encoding: .utf8) { return text }
        if data.count >= 2 {
            let bom = [UInt8](data.prefix(2))
            if bom == [0xFF, 0xFE] || bom == [0xFE, 0xFF] {
                if let text = String(data: data, encoding: .utf16) { return text }
            }
        }
        let gbk = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        if let text = String(data: data, encoding: String.Encoding(rawValue: gbk)) { return text }
        return nil
    }
}

// MARK: - Small glass button used by the capsule and the panel

final class ZGlassButton: UIButton {
    /// A minimum touch band around a small visual control (the capsule is 32 x 54 pt).
    var hitBand: CGFloat = 0

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard hitBand > 0 else { return super.point(inside: point, with: event) }
        let band = max(hitBand, max(bounds.width, bounds.height))
        let inside = bounds.insetBy(dx: (bounds.width - band) / 2, dy: (bounds.height - band) / 2).contains(point)
        // The capsule is the only ZGlassButton with a hit band, and this is the last place a touch can be turned away:
        // logging the answer shows whether a synthetic touch ever reached the capsule at all, which the overlay's own
        // hitTest cannot tell when the point misses it (2026-12-07: a drag that never arrived left no gesture log).
        if ZControlOverlay.perfTrace {
            NSLog("[ZGuide] capsule point inside=%@ p=(%.1f,%.1f) bounds=%@",
                  inside ? "yes" : "no", point.x, point.y, NSCoder.string(for: bounds))
        }
        return inside
    }

    init(symbol: String, label: String) {
        super.init(frame: .zero)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: symbol,
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold))
        config.baseForegroundColor = UIColor(white: 0.08, alpha: 1)
        configuration = config
        backgroundColor = ZGlass.capsuleTint
        accessibilityLabel = label
        layer.masksToBounds = true
        layer.borderWidth = 1 / UIScreen.main.scale
        layer.borderColor = ZGlass.border.cgColor
    }

    required init?(coder: NSCoder) { nil }
}
