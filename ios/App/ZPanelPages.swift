import UIKit

// MARK: - The control panel's row language, in UIKit (user, 2026-12-07)
//
// The two secondary pages used to host SwiftUI views inside the card. They are plain UIKit now: no hosting controller,
// no SwiftUI view, only the model and the engine functions. Everything here uses the palette's own constants so the pages
// read as part of the control layer.

enum ZPanelUI {
    static let radius = ZControlSpec.cellRadius                       // 8.4, the palette's visible row radius
    static let rowMinHeight = ZControlSpec.metrics.actionButtonHeight  // 42.0
    static let pagePadding = ZControlSpec.metrics.panelPaddingMeasured // 12.3
    static let rowPadding: CGFloat = 10
    static let sectionSpacing: CGFloat = 14
    static let rowSpacing: CGFloat = 8
    static let rowFill = ZGlass.rowTint
    static let fieldFill = UIColor(white: 1, alpha: 0.35)
    static let ink = ZGlass.ink
    static let inkSecondary = ZGlass.inkSecondary
    static let inkCaption = ZGlass.inkCaption
    static let danger = UIColor(red: 0.65, green: 0.13, blue: 0.13, alpha: 1)
    static let rowFont = UIFont.systemFont(ofSize: ZControlSpec.buttonTitleSize, weight: .medium)
    static let valueFont = UIFont.systemFont(ofSize: ZControlSpec.buttonTitleSize, weight: .regular)
    static let captionFont = UIFont.systemFont(ofSize: ZControlSpec.metrics.panelSectionFont, weight: .semibold)
    static let monoFont = UIFont.monospacedDigitSystemFont(ofSize: ZControlSpec.buttonTitleSize, weight: .regular)
}

/// One row: label on the left, a control (and optionally a chevron) on the right.
final class ZPanelRow: UIView {
    let titleLabel = UILabel()
    let trailing = UIStackView()

    init(_ title: String, control: UIView? = nil, chevron: Bool = false) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ZPanelUI.rowFill
        layer.cornerRadius = ZPanelUI.radius
        layer.cornerCurve = .continuous
        titleLabel.text = title
        titleLabel.font = ZPanelUI.rowFont
        titleLabel.textColor = ZPanelUI.ink
        titleLabel.numberOfLines = 1
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)
        trailing.axis = .horizontal
        trailing.spacing = 8
        trailing.alignment = .center
        trailing.translatesAutoresizingMaskIntoConstraints = false
        addSubview(trailing)
        if let control { trailing.addArrangedSubview(control) }
        if chevron {
            let arrow = UIImageView(image: UIImage(systemName: "chevron.right"))
            arrow.tintColor = ZPanelUI.inkSecondary
            arrow.contentMode = .scaleAspectFit
            arrow.setContentHuggingPriority(.required, for: .horizontal)
            trailing.addArrangedSubview(arrow)
        }
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: ZPanelUI.rowPadding),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            trailing.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -ZPanelUI.rowPadding),
            trailing.centerYAnchor.constraint(equalTo: centerYAnchor),
            trailing.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8),
            heightAnchor.constraint(greaterThanOrEqualToConstant: ZPanelUI.rowMinHeight)
        ])
    }

    required init?(coder: NSCoder) { nil }
}

/// A row whose control needs the full width: the label sits above it.
final class ZPanelStackRow: UIView {
    init(_ title: String, control: UIView, caption: Bool = false) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ZPanelUI.rowFill
        layer.cornerRadius = ZPanelUI.radius
        layer.cornerCurve = .continuous
        let label = UILabel()
        label.text = title
        label.font = caption ? ZPanelUI.captionFont : ZPanelUI.rowFont
        label.textColor = caption ? ZPanelUI.inkCaption : ZPanelUI.ink
        let stack = UIStackView(arrangedSubviews: [label, control])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: ZPanelUI.rowPadding),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -ZPanelUI.rowPadding),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) { nil }
}

/// A full-width action row: the palette's button, at page scale. A detail (the current value) can sit on the right.
final class ZPanelActionRow: UIControl {
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    init(_ title: String, detail: String? = nil, destructive: Bool = false, identifier: String? = nil,
         chevron: Bool = false) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ZPanelUI.rowFill
        layer.cornerRadius = ZPanelUI.radius
        layer.cornerCurve = .continuous
        titleLabel.text = title
        titleLabel.font = ZPanelUI.rowFont
        titleLabel.textColor = destructive ? ZPanelUI.danger : ZPanelUI.ink
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)
        var constraints: [NSLayoutConstraint] = [
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: ZPanelUI.rowPadding),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(greaterThanOrEqualToConstant: ZPanelUI.rowMinHeight)
        ]
        if let detail {
            detailLabel.text = detail
            detailLabel.font = ZPanelUI.valueFont
            detailLabel.textColor = ZPanelUI.inkSecondary
            detailLabel.translatesAutoresizingMaskIntoConstraints = false
            addSubview(detailLabel)
            constraints += [
                detailLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
                detailLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -ZPanelUI.rowPadding),
                detailLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8)
            ]
            if chevron {
                let arrow = UIImageView(image: UIImage(systemName: "chevron.right"))
                arrow.tintColor = ZPanelUI.inkSecondary
                arrow.translatesAutoresizingMaskIntoConstraints = false
                addSubview(arrow)
                constraints += [
                    arrow.centerYAnchor.constraint(equalTo: centerYAnchor),
                    arrow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -ZPanelUI.rowPadding),
                    detailLabel.trailingAnchor.constraint(equalTo: arrow.leadingAnchor, constant: -6)
                ]
            }
        } else {
            constraints.append(titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor,
                                                                   constant: -ZPanelUI.rowPadding))
        }
        NSLayoutConstraint.activate(constraints)
        accessibilityIdentifier = identifier
        accessibilityLabel = title
        accessibilityTraits = .button
        addTarget(self, action: #selector(touchUp), for: .touchUpInside)
        addTarget(self, action: #selector(touchDown), for: [.touchDown, .touchDragEnter])
        addTarget(self, action: #selector(touchUp), for: [.touchUpOutside, .touchCancel, .touchDragExit])
    }

    required init?(coder: NSCoder) { nil }

    @objc private func touchDown() { alpha = 0.6 }
    @objc private func touchUp() { alpha = 1 }
}

/// A small capsule action inside a row (the palette's button at chip scale).
final class ZPanelChip: UIControl {
    init(_ title: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ZPanelUI.fieldFill
        layer.cornerRadius = ZPanelUI.radius
        layer.cornerCurve = .continuous
        let label = UILabel()
        label.text = title
        label.font = ZPanelUI.valueFont
        label.textColor = ZPanelUI.ink
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 26)
        ])
        accessibilityLabel = title
        accessibilityTraits = .button
        addTarget(self, action: #selector(touchUp), for: .touchUpInside)
    }

    required init?(coder: NSCoder) { nil }

    @objc private func touchUp() {}
}

/// A section: an ink caption over rows spaced 8 apart, 14 under the caption.
final class ZPanelSectionView: UIView {
    init(title: String?, rows: [UIView]) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let outer = UIStackView()
        outer.axis = .vertical
        outer.spacing = ZPanelUI.sectionSpacing
        outer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(outer)
        if let title {
            let caption = UILabel()
            caption.text = title
            caption.font = ZPanelUI.captionFont
            caption.textColor = ZPanelUI.inkCaption
            outer.addArrangedSubview(caption)
        }
        let stack = UIStackView(arrangedSubviews: rows)
        stack.axis = .vertical
        stack.spacing = ZPanelUI.rowSpacing
        outer.addArrangedSubview(stack)
        NSLayoutConstraint.activate([
            outer.leadingAnchor.constraint(equalTo: leadingAnchor),
            outer.trailingAnchor.constraint(equalTo: trailingAnchor),
            outer.topAnchor.constraint(equalTo: topAnchor),
            outer.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }
}

/// The scrolling page inside the card: the palette's page padding and 14 between sections.
final class ZPanelScrollPage: UIScrollView, UIScrollViewDelegate {
    let stack = UIStackView()
    /// Called with true while the page is moving and false 250 ms after it stopped: the card flattens its live glass
    /// during a scroll, because a blur under moving content is re-composited every frame (2026-12-08).
    /// Every scroll event restarts the 250 ms timer, so `off` never depends on UIScrollView's end callbacks: a bounce,
    /// an extra `didScroll` after `didEndDecelerating`, or the card closing mid-scroll left the card flat for the rest
    /// of its life (#W1465 2). The timer itself is reused and only its fire date moves, so a 60 Hz scroll allocates
    /// nothing.
    var onScrollActive: ((Bool) -> Void)?
    private var flattenTimer: Timer?
    private var flattening = false

    /// Puts the glass back immediately. The card calls it before fading out and before a page rebuild, so a card is
    /// never dismissed or replaced in the flat state.
    func restoreGlass() {
        flattenTimer?.invalidate()
        flattenTimer = nil
        guard flattening else { return }
        flattening = false
        onScrollActive?(false)
    }

    private let pageName: String
    init(sections: [UIView], name: String = "page") {
        pageName = name
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        alwaysBounceVertical = true
        showsVerticalScrollIndicator = false
        delegate = self
        stack.axis = .vertical
        stack.spacing = ZPanelUI.sectionSpacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        sections.forEach { stack.addArrangedSubview($0) }
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: frameLayoutGuide.leadingAnchor, constant: ZPanelUI.pagePadding),
            stack.trailingAnchor.constraint(equalTo: frameLayoutGuide.trailingAnchor,
                                            constant: -ZPanelUI.pagePadding),
            stack.topAnchor.constraint(equalTo: contentLayoutGuide.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: contentLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) { nil }

    private func setActive(_ active: Bool) {
        guard active else {
            restoreGlass()
            return
        }
        if !flattening {
            flattening = true
            onScrollActive?(true)
        }
        if flattenTimer == nil {
            let timer = Timer(timeInterval: 0.25, repeats: false) { [weak self] _ in
                self?.restoreGlass()
            }
            RunLoop.main.add(timer, forMode: .common)
            flattenTimer = timer
        }
        flattenTimer?.fireDate = Date().addingTimeInterval(0.25)
    }

    override func layoutSubviews() {
        let started = CFAbsoluteTimeGetCurrent()
        super.layoutSubviews()
        // A page that left the window can never scroll again: put the card's glass back here as the last resort.
        if flattening && window == nil { restoreGlass() }
        ZLayoutStats.shared.record((CFAbsoluteTimeGetCurrent() - started) * 1000, page: pageName)
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { setActive(true) }
    func scrollViewDidScroll(_ scrollView: UIScrollView) { setActive(true) }
    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { setActive(false) }
    }
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { setActive(false) }
}

// MARK: - Modifier page (native)

/// The in-game modifier page: the same thirteen controls as the SwiftUI page it replaces, wired straight to the model and
/// the engine (user, 2026-12-07).
final class ZModifierPageView: UIView {
    private let game: ZGameSession
    private var speed: Double = 1
    private var values: [Int32: Int64] = [:]
    private var selectedCharId = 1
    private var charLevels: [Int: Int64] = [:]
    private var activeCharIds: Set<Int> = []
    private var recruitedCharIds: Set<Int> = []
    private var busy = false
    private let locale = Locale.current

    private var page: ZPanelScrollPage!
    /// How many times the page was built: one open must print one build (ghost report, 2026-12-08).
    private var pageBuildCount = 0
    /// Why the page was rebuilt: init / after-batch / slot-tap / role-switch (2026-12-08 freeze report).
    private var buildReason = "init"
    private var speedLabel: UILabel?
    private var speedSlider: UISlider?
    private var characterButton: UIButton?
    private var characterStepper: UIStepper?
    private var characterIdRow: ZPanelRow?
    private var valueLabels: [Int32: UILabel] = [:]
    private var addressField: UITextField?
    private var valueField: UITextField?
    private var notice: UILabel?
    /// Rows the host exposes (AliceHub's own modifier), and the hint line for a refused apply (W2547).
    private var hostFields: [ZModifierField] = []
    /// What the host said the last time the rows were read (#W2555).
    private var hostStatus: ZModifierStatus = .engineNotReady
    private var fieldHint: UILabel?

    private var charSpec: CharacterModifierSpec? { game.catalog?.characterModifier }
    private var presets: [ModifierPreset] {
        let all = game.catalog?.modifierPresets ?? []
        guard let charSpec else { return all }
        return all.filter { !charSpec.coversAddress($0.address) }
    }

    init(game: ZGameSession) {
        self.game = game
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear
        speed = ZGameOptions.speed(game.id)
        if let charSpec {
            selectedCharId = charSpec.characters.first?.id ?? charSpec.minCharId
        }
        // The page opens with placeholders; the party batch reads run on the engine queue, never on the main thread
        // (2026-12-07: each read may wait up to 200 ms, and a few hundred of them froze the page for seconds).
        buildReason = "init"
        buildPage()
        loadPartyState()
        loadHostFields()
    }

    required init?(coder: NSCoder) { nil }

    /// Everything that talks to the engine goes through this one serial queue: serial so two reads cannot contend for the
    /// engine's own gate, background so the main thread never waits for a tick.
    private let engineQueue = DispatchQueue(label: "zcontrol.engine")
    /// Set when the card goes away: results that arrive afterwards must not touch the UI.
    private var cancelled = false
    /// Addresses with a read in flight, so a repeated request is served by the first one.
    private var pendingReads: Set<Int32> = []

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { cancelled = true }
    }

    // MARK: model access

    /// Reads the party, preset and stat values off the main thread, with a one-second budget: when the engine does not
    /// answer, the remaining rows are marked as timed out instead of keeping the page half-empty forever.
    /// Reads the whole page in ONE batch call: one engine wait instead of one per value (engine bridge, 2026-12-07).
    /// The batch still runs on the engine queue, because a batch can itself wait up to 200 ms.
    private func loadPartyState() {
        guard let charSpec else { return }
        let characterIds = charSpec.characters.map(\.id)
        let flagBase = charSpec.flagBase
        let levelBase = charSpec.levelBase
        let activeMask = charSpec.activeMask
        let activeValue = charSpec.activeValue
        let recruitedMask = charSpec.recruitedMask
        let presetAddresses = presets.map(\.address)
        let statAddresses = charSpec.stats.map { $0.address(for: selectedCharId) }

        var addresses: [Int32] = []
        var flagStart = -1
        var levelStart = -1
        if flagBase != 0 {
            flagStart = addresses.count
            addresses.append(contentsOf: characterIds.map { flagBase + Int32($0) })
        }
        if levelBase != 0 {
            levelStart = addresses.count
            addresses.append(contentsOf: characterIds.map { levelBase + Int32($0) })
        }
        let presetStart = addresses.count
        addresses.append(contentsOf: presetAddresses)
        let statStart = addresses.count
        addresses.append(contentsOf: statAddresses)
        guard !addresses.isEmpty else { return }

        engineQueue.async { [weak self] in
            guard let self else { return }
            let started = CFAbsoluteTimeGetCurrent()
            let loaded = self.readBatch(addresses)
            let elapsed = (CFAbsoluteTimeGetCurrent() - started) * 1000
            var levels: [Int: Int64] = [:]
            var active: Set<Int> = []
            var recruited: Set<Int> = []
            for (index, id) in characterIds.enumerated() {
                if flagStart >= 0, let flags = loaded[addresses[flagStart + index]] {
                    if activeMask != 0 && (flags & activeMask) == activeValue { active.insert(id) }
                    if recruitedMask != 0 && (flags & recruitedMask) != 0 { recruited.insert(id) }
                }
                if levelStart >= 0, let level = loaded[addresses[levelStart + index]], level > 0 {
                    levels[id] = level
                }
            }
            var presetValues: [Int32: Int64] = [:]
            for (index, address) in presetAddresses.enumerated() {
                if let value = loaded[addresses[presetStart + index]] { presetValues[address] = value }
            }
            var statValues: [Int32: Int64] = [:]
            for (index, address) in statAddresses.enumerated() {
                if let value = loaded[addresses[statStart + index]] { statValues[address] = value }
            }
            NSLog("[ZControl] batch read count=%d got=%d ms=%.1f", addresses.count, loaded.count, elapsed)
            DispatchQueue.main.async {
                guard !self.cancelled else { return }
                self.charLevels = levels
                self.activeCharIds = active
                self.recruitedCharIds = recruited
                for (address, value) in presetValues { self.values[address] = value }
                for (address, value) in statValues { self.values[address] = value }
                self.unreadAddresses = Set(addresses.filter { loaded[$0] == nil })
                if let first = self.sortedCharacters(charSpec).first { self.selectedCharId = first.id }
                self.buildPage()
            }
        }
    }

    /// One batch read. `Int64.min` is the bridge's "not read" sentinel, never a value: those slots are dropped and the
    /// row shows "未读到" instead of a number (2026-12-07).
    private func readBatch(_ addresses: [Int32]) -> [Int32: Int64] {
        guard !addresses.isEmpty else { return [:] }
        var input = addresses
        var out = [Int64](repeating: Int64.min, count: addresses.count)
        let code = input.withUnsafeBufferPointer { buffer in
            out.withUnsafeMutableBufferPointer { values in
                ZHost.engine.readGlobalInts(buffer.baseAddress, Int32(addresses.count), values.baseAddress)
            }
        }
        guard code == 0 else {
            NSLog("[ZControl] batch read failed count=%d code=%d", addresses.count, code)
            return [:]
        }
        var result: [Int32: Int64] = [:]
        var sentinels = 0
        for (index, address) in addresses.enumerated() {
            if out[index] == Int64.min {
                sentinels += 1
                continue
            }
            result[address] = out[index]
        }
        if sentinels > 0 {
            NSLog("[ZControl] batch read failed count=%d sentinels=%d", addresses.count, sentinels)
        }
        return result
    }

    /// Stat rows whose read never came back, shown as "未读到" rather than as a value.
    private var unreadAddresses: Set<Int32> = []
    /// Rows whose single read exceeded the one-second budget: shown as "read timed out".
    private var timedOutAddresses: Set<Int32> = []

    private func sortedCharacters(_ spec: CharacterModifierSpec) -> [CharacterEntry] {
        spec.characters.enumerated().sorted { lhs, rhs in
            let lRank = rank(lhs.element.id)
            let rRank = rank(rhs.element.id)
            return lRank != rRank ? lRank < rRank : lhs.offset < rhs.offset
        }.map(\.element)
    }

    private func rank(_ id: Int) -> Int {
        activeCharIds.contains(id) ? 0 : recruitedCharIds.contains(id) ? 1 : (charLevels[id] ?? 0) > 0 ? 2 : 3
    }

    private func badge(_ entry: CharacterEntry) -> String {
        var parts = [entry.name(locale)]
        if activeCharIds.contains(entry.id) { parts.append("★") }
        if let level = charLevels[entry.id], level > 0 { parts.append("Lv.\(level)") }
        parts.append("(#\(entry.id))")
        return parts.joined(separator: " ")
    }

    private func characterTitle(_ id: Int) -> String {
        if let entry = charSpec?.characters.first(where: { $0.id == id }) { return badge(entry) }
        return "#\(id)"
    }

    /// One read or write, on the engine queue, with the same one-second budget: the main thread never waits for the
    /// engine (2026-12-07). Repeated reads of one address share the first request.
    private func access(_ address: Int32, write: Int64? = nil, then: ((Int64) -> Void)? = nil) {
        guard !busy else { return }
        if write == nil {
            if pendingReads.contains(address) { return }
            pendingReads.insert(address)
        }
        busy = true
        setBusy(true)
        engineQueue.async { [weak self] in
            guard let self else { return }
            let started = CFAbsoluteTimeGetCurrent()
            ZDiagState.shared.set(engine: write == nil ? "read addr=\(address)" : "write addr=\(address)")
            var value: Int64 = 0
            var ok: Bool
            if let write {
                ok = ZTimed("engine write addr=\(address)") { ZHost.engine.writeGlobalInt(address, write) == 0 }
                if ok {
                    // Read back through the same batch call, so the write path has one engine wait too.
                    let readBack = self.readBatch([address])[address]
                    if let readBack { value = readBack } else { value = write }
                }
            } else {
                let read = self.readBatch([address])[address]
                ok = read != nil
                if let read { value = read }
            }
            let elapsed = CFAbsoluteTimeGetCurrent() - started
            DispatchQueue.main.async {
                self.pendingReads.remove(address)
                self.busy = false
                self.setBusy(false)
                guard !self.cancelled else { return }
                if elapsed > 1 {
                    self.timedOutAddresses.insert(address)
                    self.refreshValues()
                    self.showFailure()
                    return
                }
                if ok {
                    self.values[address] = value
                    self.timedOutAddresses.remove(address)
                    then?(value)
                    self.refreshValues()
                } else {
                    self.showFailure()
                }
            }
        }
    }

    private func setBusy(_ on: Bool) {
        page?.isUserInteractionEnabled = !on
        page?.alpha = on ? 0.6 : 1
    }

    private func showFailure() {
        notice?.removeFromSuperview()
        let label = UILabel()
        label.text = ZHubLanguage.text("Operation failed")
        label.font = ZPanelUI.rowFont
        label.textColor = ZPanelUI.danger
        label.backgroundColor = ZPanelUI.fieldFill
        label.textAlignment = .center
        label.layer.cornerRadius = ZPanelUI.radius
        label.layer.masksToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            label.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.7),
            label.heightAnchor.constraint(equalToConstant: 34)
        ])
        notice = label
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak label] in label?.removeFromSuperview() }
    }

    private func refreshValues() {
        for (address, label) in valueLabels {
            if let value = values[address] {
                label.text = "= \(value)"
            } else if unreadAddresses.contains(address) {
                label.text = ZHubLanguage.text("not read")
            } else if timedOutAddresses.contains(address) {
                label.text = ZHubLanguage.text("read timed out")
            } else {
                label.text = "—"
            }
        }
    }

    // MARK: page

    override func layoutSubviews() {
        let started = CFAbsoluteTimeGetCurrent()
        super.layoutSubviews()
        ZLayoutStats.shared.record((CFAbsoluteTimeGetCurrent() - started) * 1000, page: "modifier")
    }

    private func buildPage() {
        // A rebuild has to remove the previous page first: without this the second build (init, then the batch read
        // coming back) stacked a second scroll view on top, and the one underneath stayed put while the other scrolled —
        // the "ghost / one layer does not scroll" report (2026-12-08).
        page?.restoreGlass()
        page?.removeFromSuperview()
        pageBuildCount += 1
        let buildStarted = CFAbsoluteTimeGetCurrent()
        defer {
            let rows = page?.stack.arrangedSubviews.count ?? 0
            NSLog("[ZControl] page build cost ms=%.1f page=modifier rows=%d reason=%@",
                  (CFAbsoluteTimeGetCurrent() - buildStarted) * 1000, rows, buildReason)
            NSLog("[ZControl] page build n=%d", pageBuildCount)
        }
        if !hostFields.isEmpty {
            buildHostFieldPage()
            return
        }
        // No rows: an engine that is not ready yet, or a game the host's modifier has no table for (#W2555). Never a
        // blank page, and never the AGE address page, which a non-AGE game cannot fill.
        if hostStatus != .ready || game.catalog == nil {
            buildHostStatusPage()
            return
        }

        var sections: [UIView] = []
        sections.append(ZPanelSectionView(title: ZHubLanguage.text("Game speed"), rows: [speedRow()]))

        if !presets.isEmpty {
            var rows: [UIView] = []
            for preset in presets {
                rows.append(valueRow(title: preset.label(locale),
                                     address: preset.address,
                                     display: preset.displayAddress,
                                     quick: preset.quickValues))
            }
            sections.append(ZPanelSectionView(title: ZHubLanguage.text("Modifier presets"), rows: rows))
        }

        if let charSpec {
            var rows: [UIView] = [characterRow(charSpec), characterStepperRow(charSpec)]
            for stat in charSpec.stats {
                rows.append(valueRow(title: stat.label(locale),
                                     address: stat.address(for: selectedCharId),
                                     display: stat.displayAddress(for: selectedCharId),
                                     quick: stat.quickValues))
            }
            sections.append(ZPanelSectionView(title: ZHubLanguage.text("Party & characters"), rows: rows))
        }

        if presets.isEmpty && charSpec == nil {
            sections.append(ZPanelSectionView(title: nil, rows: [
                ZPanelRow(ZHubLanguage.text("No modifier entries are defined for this game yet.")),
                ZPanelRow(ZHubLanguage.text("Game speed above is always available."))
            ]))
        }

        sections.append(ZPanelSectionView(title: ZHubLanguage.text("Custom global variable"), rows: customRows()))
        page = ZPanelScrollPage(sections: sections, name: "modifier")
        addSubview(page)
        NSLayoutConstraint.activate([
            page.leadingAnchor.constraint(equalTo: leadingAnchor),
            page.trailingAnchor.constraint(equalTo: trailingAnchor),
            page.topAnchor.constraint(equalTo: topAnchor),
            page.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        refreshValues()
    }

    // MARK: - The host's own modifier (W2547)

    /// Reads the host's field list off the main thread (it can wait for the engine) and rebuilds when it arrived.
    /// While the engine is not ready the page asks again, up to ten seconds, then says so and stops (#W2555).
    private func loadHostFields(attempt: Int = 0) {
        engineQueue.async { [weak self] in
            let status = ZHost.engine.modifierStatus()
            let fields = status == .ready ? ZHost.engine.modifierFields() : []
            DispatchQueue.main.async {
                guard let self, !self.cancelled else { return }
                self.hostStatus = status
                self.hostFields = fields
                self.buildReason = fields.isEmpty ? "empty" : "fields"
                self.buildPage()
                if fields.isEmpty, status == .engineNotReady, attempt < 20 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                        self?.loadHostFields(attempt: attempt + 1)
                    }
                }
            }
        }
    }

    /// The page when there is nothing to show: one honest line, in Chinese, and a manual retry.
    private func buildHostStatusPage() {
        let line: String
        switch hostStatus {
        case .engineNotReady:
            line = ZHubLanguage.text("The engine is not ready yet; the modifier data cannot be read")
        case .noFieldTable, .ready:
            line = ZHubLanguage.text("This game has no modifier data")
        }
        let retry = UIButton(type: .system)
        retry.setTitle(ZHubLanguage.text("Refresh"), for: .normal)
        retry.titleLabel?.font = ZPanelUI.valueFont
        retry.setTitleColor(ZPanelUI.ink, for: .normal)
        retry.addAction(UIAction { [weak self] _ in self?.loadHostFields() }, for: .touchUpInside)
        let sections: [UIView] = [
            ZPanelSectionView(title: ZHubLanguage.text("Modifier"),
                              rows: [ZPanelRow(line), ZPanelRow(ZHubLanguage.text("Refresh"), control: retry)])
        ]
        page = ZPanelScrollPage(sections: sections, name: "modifier")
        addSubview(page)
        NSLayoutConstraint.activate([
            page.leadingAnchor.constraint(equalTo: leadingAnchor),
            page.trailingAnchor.constraint(equalTo: trailingAnchor),
            page.topAnchor.constraint(equalTo: topAnchor),
            page.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        NSLog("[ZControl] modifier page empty status=%@", hostStatus == .engineNotReady ? "engine-not-ready" : "no-field-table")
    }

    /// The page when the host has its own modifier: one section, one row per field, the same rows and chips the AGE page
    /// uses, so the look does not change (W2547).
    private func buildHostFieldPage() {
        let rows: [UIView] = hostFields.map { hostFieldRow($0) }
        let sections: [UIView] = [ZPanelSectionView(title: ZHubLanguage.text("Modifier"), rows: rows)]
        page = ZPanelScrollPage(sections: sections, name: "modifier")
        addSubview(page)
        NSLayoutConstraint.activate([
            page.leadingAnchor.constraint(equalTo: leadingAnchor),
            page.trailingAnchor.constraint(equalTo: trailingAnchor),
            page.topAnchor.constraint(equalTo: topAnchor),
            page.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    private func hostFieldRow(_ field: ZModifierField) -> UIView {
        let title = field.locked
            ? ZHubLanguage.text(field.value != 0 ? "On" : "Off")
            : String(field.value)
        let chip = ZPanelChip(title)
        chip.addAction(UIAction { [weak self] _ in self?.editHostField(field) }, for: .touchUpInside)
        return ZPanelRow(field.title, control: chip)
    }

    private func editHostField(_ field: ZModifierField) {
        // A lock row is a switch, not a number: tapping it flips the bit.
        if field.locked {
            applyHostField(field, field.value == 0 ? 1 : 0)
            return
        }
        guard let host = window?.rootViewController else { return }
        let alert = UIAlertController(title: field.title, message: nil, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = String(field.value)
            textField.keyboardType = .numbersAndPunctuation
        }
        alert.addAction(UIAlertAction(title: ZHubLanguage.text("Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: ZHubLanguage.text("Apply"), style: .default) { [weak self, weak alert] _ in
            guard let text = alert?.textFields?.first?.text,
                  let value = Int64(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
            self?.applyHostField(field, value)
        })
        host.present(alert, animated: true)
    }

    /// One write through the host, then the rows are read back: the page never shows a value the engine did not take.
    private func applyHostField(_ field: ZModifierField, _ value: Int64) {
        let code = ZHost.engine.modifierApply([field.id: value])
        NSLog("[ZControl] modifier apply id=%@ value=%lld code=%d", field.id, value, code)
        if code != 0 {
            showFieldHint(ZHubLanguage.text("The engine did not apply this change."))
            return
        }
        loadHostFields()
    }

    private func showFieldHint(_ text: String) {
        fieldHint?.removeFromSuperview()
        let label = UILabel()
        label.text = text
        label.textColor = .white
        label.backgroundColor = UIColor(white: 0.12, alpha: 0.88)
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textAlignment = .center
        label.numberOfLines = 1
        label.layer.cornerRadius = 7
        label.layer.cornerCurve = .continuous
        label.layer.masksToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            label.heightAnchor.constraint(equalToConstant: 26),
            label.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.8)
        ])
        fieldHint = label
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak label] in label?.removeFromSuperview() }
    }

    private func speedRow() -> UIView {
        // Start on what the engine holds, not on last session's local value (#W2563). -2 (no engine yet) keeps the
        // local default and only logs.
        let live = ZHost.engine.gameSpeed()
        if live > 0 {
            speed = min(8, max(0.5, Double(live) / 100))
        } else {
            NSLog("[ZControl] game speed read back code=%d, keeping local default %.2f", live, speed)
        }
        let value = UILabel()
        value.font = ZPanelUI.monoFont
        value.textColor = ZPanelUI.inkSecondary
        value.text = String(format: "%.2f×", speed)
        speedLabel = value
        let slider = UISlider()
        slider.minimumValue = 0.5
        slider.maximumValue = 8
        slider.value = Float(speed)
        slider.minimumTrackTintColor = ZPanelUI.ink
        slider.maximumTrackTintColor = ZPanelUI.inkCaption
        slider.addTarget(self, action: #selector(speedChanged), for: .valueChanged)
        speedSlider = slider
        let header = ZPanelRow(ZHubLanguage.text("Speed"), control: value)
        let container = UIStackView(arrangedSubviews: [header, slider])
        container.axis = .vertical
        container.spacing = 6
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.backgroundColor = ZPanelUI.rowFill
        wrapper.layer.cornerRadius = ZPanelUI.radius
        wrapper.layer.cornerCurve = .continuous
        container.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(container)
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            container.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            container.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -6)
        ])
        // The inner row keeps the fill of the wrapper: it is the same wash.
        header.backgroundColor = .clear
        return wrapper
    }

    @objc private func speedChanged() {
        guard let slider = speedSlider else { return }
        speed = Double(slider.value)
        speedLabel?.text = String(format: "%.2f×", speed)
        UserDefaults.standard.set(speed, forKey: ZGameOptions.speedKey(game.id))
        let code = ZTimed("engine speed") { ZHost.engine.setSpeed(Float(speed)) }
        guard code >= 0 else {
            // No engine yet (`-2`): keep what the user set, claim nothing, no notice (#W2563).
            NSLog("[ZControl] game speed not applied code=%d", code)
            return
        }
        // Show the value the engine actually holds: a clamped request springs the slider back (#W2563).
        let live = ZHost.engine.gameSpeed()
        guard live > 0 else { return }
        speed = min(8, max(0.5, Double(live) / 100))
        slider.value = Float(speed)
        speedLabel?.text = String(format: "%.2f×", speed)
        NSLog("[ZControl] game speed live=%d slider=%.2f", live, speed)
    }

    private func characterRow(_ spec: CharacterModifierSpec) -> UIView {
        let button = UIButton(type: .system)
        button.setTitle(characterTitle(selectedCharId), for: .normal)
        button.titleLabel?.font = ZPanelUI.valueFont
        button.setTitleColor(ZPanelUI.inkSecondary, for: .normal)
        button.showsMenuAsPrimaryAction = true
        button.menu = characterMenu(spec)
        characterButton = button
        return ZPanelRow(ZHubLanguage.text("Character"), control: button)
    }

    private func characterMenu(_ spec: CharacterModifierSpec) -> UIMenu {
        var entries = sortedCharacters(spec).map { entry in
            UIAction(title: badge(entry)) { [weak self] _ in self?.selectCharacter(entry.id) }
        }
        if !spec.characters.contains(where: { $0.id == selectedCharId }) {
            entries.append(UIAction(title: "#\(selectedCharId)") { [weak self] _ in
                self?.selectCharacter(self?.selectedCharId ?? 1)
            })
        }
        return UIMenu(children: entries)
    }

    private func characterStepperRow(_ spec: CharacterModifierSpec) -> UIView {
        let stepper = UIStepper()
        stepper.minimumValue = Double(spec.minCharId)
        stepper.maximumValue = Double(spec.maxCharId)
        stepper.value = Double(selectedCharId)
        stepper.tintColor = ZPanelUI.ink
        stepper.addTarget(self, action: #selector(characterIdChanged), for: .valueChanged)
        characterStepper = stepper
        let row = ZPanelRow("Character ID: #\(selectedCharId)", control: stepper)
        characterIdRow = row
        return row
    }

    @objc private func characterIdChanged() {
        guard let stepper = characterStepper else { return }
        selectCharacter(Int(stepper.value))
    }

    private func selectCharacter(_ id: Int) {
        selectedCharId = id
        characterStepper?.value = Double(id)
        characterIdRow?.titleLabel.text = "Character ID: #\(id)"
        characterButton?.setTitle(characterTitle(id), for: .normal)
        if let spec = charSpec { characterButton?.menu = characterMenu(spec) }
        // Re-read every stat for the new character on the engine queue, then rebuild: the main thread never waits.
        guard let spec = charSpec else { return }
        let addresses = spec.stats.map { $0.address(for: id) }
        engineQueue.async { [weak self] in
            guard let self else { return }
            let started = CFAbsoluteTimeGetCurrent()
            let loaded = self.readBatch(addresses)
            DispatchQueue.main.async {
                guard !self.cancelled else { return }
                for (address, value) in loaded { self.values[address] = value }
                self.unreadAddresses = Set(addresses.filter { loaded[$0] == nil })
                self.buildPage()
            }
            NSLog("[ZControl] timing modifier stats ms=%.1f", (CFAbsoluteTimeGetCurrent() - started) * 1000)
        }
    }

    private func rebuildStatRows() {
        guard let spec = charSpec else { return }
        for stat in spec.stats {
            let address = stat.address(for: selectedCharId)
            valueLabels[address]?.text = values[address].map { "= \($0)" } ?? ""
        }
        refreshValues()
    }

    private func valueRow(title: String, address: Int32, display: String, quick: [Int64]) -> UIView {
        let value = UILabel()
        value.font = ZPanelUI.monoFont
        value.textColor = ZPanelUI.inkSecondary
        value.text = values[address].map { "= \($0)" } ?? (unreadAddresses.contains(address) ? ZHubLanguage.text("not read") : timedOutAddresses.contains(address) ? ZHubLanguage.text("read timed out") : "—")
        valueLabels[address] = value
        let addressLabel = UILabel()
        addressLabel.text = display
        addressLabel.font = ZPanelUI.monoFont
        addressLabel.textColor = ZPanelUI.inkSecondary
        let titles = UIStackView(arrangedSubviews: [addressLabel, value])
        titles.axis = .vertical
        titles.spacing = 2
        var chips: [UIView] = []
        let read = ZPanelChip(ZHubLanguage.text("Read"))
        read.addTarget(self, action: #selector(readTapped(_:)), for: .touchUpInside)
        read.tag = Int(address)
        chips.append(read)
        for quickValue in quick {
            let chip = ZPanelChip(quickValue.formatted())
            chip.addTarget(self, action: #selector(writeTapped(_:)), for: .touchUpInside)
            chip.tag = Int(address)
            chip.accessibilityValue = String(quickValue)
            chips.append(chip)
        }
        let chipRow = UIStackView(arrangedSubviews: chips)
        chipRow.axis = .horizontal
        chipRow.spacing = 6
        chipRow.alignment = .center
        let stack = UIStackView(arrangedSubviews: [titles, chipRow])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.backgroundColor = ZPanelUI.rowFill
        wrapper.layer.cornerRadius = ZPanelUI.radius
        wrapper.layer.cornerCurve = .continuous
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = ZPanelUI.rowFont
        titleLabel.textColor = ZPanelUI.ink
        let outer = UIStackView(arrangedSubviews: [titleLabel, stack])
        outer.axis = .vertical
        outer.spacing = 5
        outer.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(outer)
        NSLayoutConstraint.activate([
            outer.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: ZPanelUI.rowPadding),
            outer.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -ZPanelUI.rowPadding),
            outer.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 8),
            outer.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -8)
        ])
        return wrapper
    }

    @objc private func readTapped(_ sender: UIControl) {
        access(Int32(sender.tag)) { [weak self] _ in self?.refreshValues() }
    }

    @objc private func writeTapped(_ sender: UIControl) {
        guard let raw = sender.accessibilityValue, let value = Int64(raw) else { return }
        access(Int32(sender.tag), write: value) { [weak self] _ in self?.refreshValues() }
    }

    private func customRows() -> [UIView] {
        let address = UITextField()
        address.placeholder = ZHubLanguage.text("Address (hex or decimal)")
        address.font = ZPanelUI.monoFont
        address.textColor = ZPanelUI.ink
        address.autocapitalizationType = .none
        address.autocorrectionType = .no
        address.backgroundColor = ZPanelUI.fieldFill
        address.layer.cornerRadius = ZPanelUI.radius
        address.layer.cornerCurve = .continuous
        address.setLeftPadding(8)
        addressField = address

        let value = UITextField()
        value.placeholder = ZHubLanguage.text("Value (integer)")
        value.font = ZPanelUI.monoFont
        value.textColor = ZPanelUI.ink
        value.keyboardType = .numbersAndPunctuation
        value.backgroundColor = ZPanelUI.fieldFill
        value.layer.cornerRadius = ZPanelUI.radius
        value.layer.cornerCurve = .continuous
        value.setLeftPadding(8)
        valueField = value

        let read = ZPanelChip(ZHubLanguage.text("Read"))
        read.addTarget(self, action: #selector(customRead), for: .touchUpInside)
        let write = ZPanelChip(ZHubLanguage.text("Write"))
        write.addTarget(self, action: #selector(customWrite), for: .touchUpInside)
        let chips = UIStackView(arrangedSubviews: [read, write])
        chips.axis = .horizontal
        chips.spacing = 6
        chips.alignment = .leading

        return [
            ZPanelStackRow(ZHubLanguage.text("Address"), control: address, caption: true),
            ZPanelStackRow(ZHubLanguage.text("Value"), control: value, caption: true),
            chips
        ]
    }

    private var parsedAddress: Int32? {
        let clean = (addressField?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.lowercased().hasPrefix("0x") ? Int32(clean.dropFirst(2), radix: 16) : Int32(clean)
    }

    @objc private func customRead() {
        guard let address = parsedAddress else { showFailure(); return }
        access(address) { [weak self] value in
            self?.valueField?.text = String(value)
            self?.refreshValues()
        }
    }

    @objc private func customWrite() {
        guard let address = parsedAddress,
              let value = Int64((valueField?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
        else { showFailure(); return }
        access(address, write: value) { [weak self] _ in self?.refreshValues() }
    }
}

private extension UITextField {
    func setLeftPadding(_ amount: CGFloat) {
        let spacer = UIView(frame: CGRect(x: 0, y: 0, width: amount, height: 1))
        leftView = spacer
        leftViewMode = .always
    }
}

// MARK: - Gamepad page (native)

/// The in-game gamepad page: the same thirty-five controls as the SwiftUI page it replaces, wired straight to
/// `ZGamepadProfile` / `ZGamepadProfiles` (user, 2026-12-07).
final class ZGamepadPageView: UIView {
    private let gameID: String?
    private let onSave: (() -> Void)?
    /// One line of small text when the engine refuses the profile (W2547).
    private var engineHint: UILabel?
    private var profile = ZGamepadProfile()
    private var usesOverride = false
    private var selected: UUID?
    private var editingSlot: String?

    private var page: ZPanelScrollPage!
    /// How many times the page was built: one open must print one build (ghost report, 2026-12-08).
    private var pageBuildCount = 0
    /// Why the page was rebuilt: init / after-batch / slot-tap / role-switch (2026-12-08 freeze report).
    private var buildReason = "init"
    private var preview: ZPadPreviewView?
    private var overrideSwitch: UISwitch?
    /// The list page is built once and reused: rebuilding its thirty-odd rows on every slot tap was the 588 ms freeze
    /// (2026-12-08). Only the small editor page is built on a tap.
    private var listPage: ZPanelScrollPage?
    /// Constraints of the page currently attached: deactivated before the next one is added.
    private var pageConstraints: [NSLayoutConstraint] = []

    init(gameID: String?, onSave: (() -> Void)?) {
        self.gameID = gameID
        self.onSave = onSave
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear
        profile = ZGamepadProfiles.load(gameID)
        usesOverride = gameID.map(ZGamepadProfiles.hasOverride) ?? false
        buildReason = "init"
        buildPage()
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        let started = CFAbsoluteTimeGetCurrent()
        super.layoutSubviews()
        ZLayoutStats.shared.record((CFAbsoluteTimeGetCurrent() - started) * 1000, page: "gamepad")
    }

    private func buildPage() {
        page?.restoreGlass()
        page?.removeFromSuperview()
        pageBuildCount += 1
        let buildStarted = CFAbsoluteTimeGetCurrent()
        defer {
            let rows = page?.stack.arrangedSubviews.count ?? 0
            NSLog("[ZControl] page build cost ms=%.1f page=gamepad rows=%d reason=%@",
                  (CFAbsoluteTimeGetCurrent() - buildStarted) * 1000, rows, buildReason)
            NSLog("[ZControl] page build n=%d", pageBuildCount)
        }
        if let slot = editingSlot {
            // Only the small editor is built; the list page is kept and re-attached when Back is tapped.
            page = ZPanelScrollPage(sections: [
                ZPanelSectionView(title: nil, rows: [backRow()]),
                ZPanelSectionView(title: slot, rows: actionRows(for: slot))
            ])
            accessibilityIdentifier = "action-editor"
        } else if let cached = listPage {
            page = cached
            accessibilityIdentifier = "gamepad.page"
        } else {
            page = ZPanelScrollPage(sections: listSections(), name: "gamepad")
            listPage = page
            accessibilityIdentifier = "gamepad.page"
        }
        NSLayoutConstraint.deactivate(pageConstraints)
        addSubview(page)
        pageConstraints = [
            page.leadingAnchor.constraint(equalTo: leadingAnchor),
            page.trailingAnchor.constraint(equalTo: trailingAnchor),
            page.topAnchor.constraint(equalTo: topAnchor),
            page.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]
        NSLayoutConstraint.activate(pageConstraints)
    }

    private func listSections() -> [UIView] {
        var sections: [UIView] = []
        if gameID != nil {
            let toggle = UISwitch()
            toggle.isOn = usesOverride
            toggle.onTintColor = ZPanelUI.ink
            toggle.addTarget(self, action: #selector(overrideChanged), for: .valueChanged)
            overrideSwitch = toggle
            sections.append(ZPanelSectionView(title: nil,
                                              rows: [ZPanelRow(ZHubLanguage.text("Use per-game profile"),
                                                               control: toggle)]))
        }
        sections.append(touchSection())
        sections.append(controllerSection())
        sections.append(ZPanelSectionView(title: nil, rows: [
            actionRow(ZHubLanguage.text("Save profile")) { [weak self] in self?.saveProfile() },
            actionRow(ZHubLanguage.text("Reset profile"), destructive: true) { [weak self] in self?.resetProfile() }
        ]))
        sections.append(ZPanelSectionView(title: ZHubLanguage.text("Bindings"), rows: slotRows()))
        return sections
    }

    @objc private func overrideChanged() {
        guard let gameID, let overrideSwitch else { return }
        usesOverride = overrideSwitch.isOn
        if usesOverride {
            ZGamepadProfiles.save(profile, for: gameID)
        } else {
            ZGamepadProfiles.reset(gameID)
            profile = ZGamepadProfiles.load(nil)
        }
        onSave?()
        applyProfileToEngine()
        buildReason = "toggle"
        buildPage()
    }

    private func touchSection() -> UIView {
        var rows: [UIView] = []
        let show = UISwitch()
        show.isOn = profile.touchEnabled
        show.onTintColor = ZPanelUI.ink
        show.addTarget(self, action: #selector(touchEnabledChanged), for: .valueChanged)
        rows.append(ZPanelRow(ZHubLanguage.text("Show virtual controls"), control: show))

        rows.append(sliderRow(ZHubLanguage.text("Opacity"), value: profile.opacity, range: 0.15...1) {
            [weak self] value in self?.profile.opacity = value
        })
        rows.append(sliderRow(ZHubLanguage.text("Size"), value: profile.scale, range: 0.5...1.5) { [weak self] value in
            self?.profile.scale = value
        })

        let presets: [(String, () -> Void)] = [
            (ZHubLanguage.text("Visual novel"), { [weak self] in self?.profile.controls = ZGamepadProfile.visualNovel }),
            ("RPG", { [weak self] in self?.profile.controls = ZGamepadProfile.rpg }),
            (ZHubLanguage.text("Empty layout"), { [weak self] in self?.profile.controls = [] })
        ]
        var chips: [UIView] = []
        for (title, action) in presets {
            let chip = ZPanelChip(title)
            chip.addTarget(self, action: #selector(presetTapped(_:)), for: .touchUpInside)
            chip.accessibilityValue = title
            chip.tag = chips.count
            presetActions[chips.count] = action
            chips.append(chip)
        }
        let chipRow = UIStackView(arrangedSubviews: chips)
        chipRow.axis = .horizontal
        chipRow.spacing = 6
        rows.append(ZPanelStackRow(ZHubLanguage.text("Layout presets"), control: chipRow))

        let canvas = ZPadPreviewView()
        canvas.controls = profile.controls
        canvas.selected = selected
        canvas.onSelect = { [weak self] id in
            self?.selected = id
            self?.buildPage()
        }
        canvas.onMove = { [weak self] id, x, y in
            guard let self, let index = self.profile.controls.firstIndex(where: { $0.id == id }) else { return }
            self.profile.controls[index].x = x
            self.profile.controls[index].y = y
        }
        preview = canvas
        rows.append(ZPanelStackRow(ZHubLanguage.text("Preview"), control: canvas, caption: true))

        rows.append(actionRow(ZHubLanguage.text("Add button")) { [weak self] in self?.addControl(directional: false) })
        rows.append(actionRow(ZHubLanguage.text("Add directional control")) { [weak self] in
            self?.addControl(directional: true)
        })
        if let id = selected, let index = profile.controls.firstIndex(where: { $0.id == id }) {
            rows.append(contentsOf: controlEditorRows(profile.controls[index]))
            rows.append(actionRow(ZHubLanguage.text("Remove control"), destructive: true) { [weak self] in
                self?.profile.controls.removeAll { $0.id == id }
                self?.selected = nil
                self?.buildPage()
            })
        }
        return ZPanelSectionView(title: ZHubLanguage.text("Touch layout"), rows: rows)
    }

    private var presetActions: [Int: () -> Void] = [:]

    @objc private func presetTapped(_ sender: UIControl) {
        presetActions[sender.tag]?()
        selected = nil
        buildReason = "preset"
        buildPage()
    }

    @objc private func touchEnabledChanged(_ sender: UISwitch) {
        profile.touchEnabled = sender.isOn
    }

    private func controllerSection() -> UIView {
        var rows: [UIView] = []
        rows.append(switchRow(ZHubLanguage.text("Enable controller"), isOn: profile.controllerEnabled) {
            [weak self] on in self?.profile.controllerEnabled = on
        })
        rows.append(switchRow(ZHubLanguage.text("Swap A/B and X/Y"), isOn: profile.swapFaceButtons) {
            [weak self] on in self?.profile.swapFaceButtons = on
        })
        rows.append(switchRow(ZHubLanguage.text("Controller rumble"), isOn: profile.rumbleEnabled ?? false) {
            [weak self] on in self?.profile.rumbleEnabled = on
        })
        rows.append(menuRow(ZHubLanguage.text("Left stick"), current: axisText(profile.stick),
                            options: PadAxisMode.allCases.map { (axisText($0), $0) }) { [weak self] mode in
            self?.profile.stick = mode
        })
        rows.append(menuRow(ZHubLanguage.text("Right stick"), current: axisText(profile.rightStick),
                            options: PadAxisMode.allCases.map { (axisText($0), $0) }) { [weak self] mode in
            self?.profile.rightStick = mode
        })
        rows.append(menuRow(ZHubLanguage.text("D-pad"), current: axisText(profile.dpad),
                            options: PadAxisMode.allCases.map { (axisText($0), $0) }) { [weak self] mode in
            self?.profile.dpad = mode
        })
        rows.append(sliderRow(ZHubLanguage.text("Dead zone"), value: profile.deadZone, range: 0...0.85) {
            [weak self] value in self?.profile.deadZone = value
        })
        rows.append(sliderRow(ZHubLanguage.text("Cursor speed"), value: profile.cursorSpeed, range: 0.2...3) {
            [weak self] value in self?.profile.cursorSpeed = value
        })
        return ZPanelSectionView(title: ZHubLanguage.text("Physical controller"), rows: rows)
    }

    private func slotRows() -> [UIView] {
        ZGamepadProfile.slots.enumerated().map { index, slot in
            let row = ZPanelActionRow(slot, detail: slotSummary(slot), identifier: slot, chevron: true)
            row.tag = index
            row.addTarget(self, action: #selector(slotTapped(_:)), for: .touchUpInside)
            return row
        }
    }

    @objc private func slotTapped(_ sender: UIControl) {
        let slot = ZGamepadProfile.slots[sender.tag]
        NSLog("[ZControl] slot tap id=%@", slot)
        buildReason = "slot-tap"
        editingSlot = slot
        buildPage()
    }

    private func backRow() -> UIView {
        let row = actionRow(ZHubLanguage.text("Back")) { [weak self] in
            self?.buildReason = "slot-back"
            self?.editingSlot = nil
            self?.buildPage()
        }
        row.accessibilityIdentifier = "action-editor-back"
        return row
    }

    private func slotSummary(_ slot: String) -> String {
        let action = profile.binding(for: slot)
        switch action.kind {
        case .none: return ZHubLanguage.text("None")
        case .key, .combination, .mouse, .wheel, .joyButton: return "\(action.kind.rawValue) \(action.code)"
        default: return action.kind.rawValue
        }
    }

    private func saveProfile() {
        ZGamepadProfiles.save(profile, for: gameID)
        onSave?()
        applyProfileToEngine()
        NSLog("[ZControl] gamepad profile saved game=%@", gameID ?? "global")
    }

    /// Hands the profile the page just edited to the engine, in the engine's own schema (#W2555): unknown keys are
    /// dropped silently by the engine, so the payload is built by `engineJSON()` and checked before it leaves.
    private func applyProfileToEngine() {
        let payload = profile.engineJSON()
        let physical = payload["physical"] as? [String: Any]
        let bindings = physical?["bindings"] as? [String: Any]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else {
            NSLog("[ZControl] gamepad json encode failed")
            showEngineHint(ZHubLanguage.text("The engine did not accept this profile."))
            return
        }
        guard physical != nil, bindings?.count == 17 else {
            NSLog("[ZControl] gamepad json self-check failed physical=%@ bindings=%d",
                  physical == nil ? "nil" : "ok", bindings?.count ?? -1)
            showEngineHint(ZHubLanguage.text("The engine did not accept this profile."))
            return
        }
        let code = ZHost.engine.applyGamepadJSON(json)
        NSLog("[ZControl] gamepad engine json keys=%d bindings=17 bytes=%d code=%d",
              physical?.count ?? 0, json.utf8.count, code)
        if code != 0 { showEngineHint(ZHubLanguage.text("The engine did not accept this profile.")) }
    }

    /// One line of small text at the bottom of the page, gone after two seconds.
    private func showEngineHint(_ text: String) {
        engineHint?.removeFromSuperview()
        let label = UILabel()
        label.text = text
        label.textColor = .white
        label.backgroundColor = UIColor(white: 0.12, alpha: 0.88)
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textAlignment = .center
        label.numberOfLines = 1
        label.layer.cornerRadius = 7
        label.layer.cornerCurve = .continuous
        label.layer.masksToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            label.heightAnchor.constraint(equalToConstant: 26),
            label.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.8)
        ])
        engineHint = label
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak label] in label?.removeFromSuperview() }
    }

    private func resetProfile() {
        ZGamepadProfiles.reset(gameID)
        profile = ZGamepadProfiles.load(gameID)
        applyProfileToEngine()
        if gameID != nil { usesOverride = false }
        onSave?()
        buildReason = "reset"
        buildPage()
        NSLog("[ZControl] gamepad profile reset game=%@", gameID ?? "global")
    }

    private func addControl(directional: Bool) {
        let control = directional
            ? ZPadControl(title: "＋", x: 0.5, y: 0.65, axis: .arrows)
            : ZPadControl(title: "A", x: 0.5, y: 0.5, action: .key(13))
        profile.controls.append(control)
        selected = control.id
        buildReason = "add-control"
        buildPage()
    }

    // MARK: control editor

    private func controlEditorRows(_ control: ZPadControl) -> [UIView] {
        var rows: [UIView] = []
        rows.append(textRow(ZHubLanguage.text("Button label"), value: control.title) { [weak self] text in
            self?.updateControl(control.id) { $0.title = text }
        })
        rows.append(switchRow(ZHubLanguage.text("Visible"), isOn: control.visible) { [weak self] on in
            self?.updateControl(control.id) { $0.visible = on }
        })
        rows.append(sliderRow(ZHubLanguage.text("Size"), value: control.scale, range: 0.5...2.0) { [weak self] value in
            self?.updateControl(control.id) { $0.scale = value }
        })
        rows.append(sliderRow(ZHubLanguage.text("Opacity"), value: control.opacity, range: 0.15...1) { [weak self] value in
            self?.updateControl(control.id) { $0.opacity = value }
        })
        rows.append(menuRow(ZHubLanguage.text("Shape"), current: shapeText(control.shape),
                            options: ZPadControl.Shape.allCases.map { (shapeText($0), $0) }) { [weak self] shape in
            self?.updateControl(control.id) { $0.shape = shape }
        })
        if control.axis != nil {
            rows.append(menuRow(ZHubLanguage.text("Movement"), current: axisText(control.axis ?? .none),
                                options: PadAxisMode.allCases.map { (axisText($0), $0) }) { [weak self] mode in
                self?.updateControl(control.id) { $0.axis = mode }
            })
        } else {
            rows.append(contentsOf: actionRows(forControl: control.id))
        }
        return rows
    }

    private func updateControl(_ id: UUID, _ change: (inout ZPadControl) -> Void) {
        guard let index = profile.controls.firstIndex(where: { $0.id == id }) else { return }
        change(&profile.controls[index])
        preview?.controls = profile.controls
        preview?.reload()
    }

    // MARK: action editor

    private func actionRows(for slot: String) -> [UIView] {
        actionRows(action: Binding2(get: { [weak self] in self?.profile.binding(for: slot) ?? ZPadAction() },
                                    set: { [weak self] action in self?.profile.bindings[slot] = action }))
    }

    private func actionRows(forControl id: UUID) -> [UIView] {
        actionRows(action: Binding2(get: { [weak self] in
            self?.profile.controls.first(where: { $0.id == id })?.action ?? ZPadAction()
        }, set: { [weak self] newAction in
            self?.updateControl(id) { $0.action = newAction }
        }))
    }

    /// The eleven kinds, the code/modifier steppers and the latch toggle: the same rows the SwiftUI editor had.
    private func actionRows(action: Binding2<ZPadAction>) -> [UIView] {
        var rows: [UIView] = []
        let current = action.get()
        rows.append(menuRow(ZHubLanguage.text("Action"), current: kindText(current.kind),
                            options: ZPadAction.Kind.allCases.map { (kindText($0), $0) }) { [weak self] kind in
            var updated = action.get()
            updated = updated.selecting(kind)
            action.set(updated)
            self?.buildPage()
        })
        switch current.kind {
        case .key, .combination:
            rows.append(stepperRow(ZHubLanguage.text("Code"), value: Int(current.code), range: 0...255) { [weak self] value in
                var updated = action.get()
                updated.code = Int32(value)
                action.set(updated)
                self?.buildPage()
            })
            if current.kind == .combination {
                rows.append(stepperRow(ZHubLanguage.text("Modifier key code"), value: Int(current.modifier),
                                       range: 0...255) { [weak self] value in
                    var updated = action.get()
                    updated.modifier = Int32(value)
                    action.set(updated)
                    self?.buildPage()
                })
            }
        case .joyButton:
            rows.append(stepperRow(ZHubLanguage.text("Code"), value: Int(current.code), range: 0...31) { [weak self] value in
                var updated = action.get()
                updated.code = Int32(value)
                action.set(updated)
                self?.buildPage()
            })
        case .mouse:
            rows.append(menuRow(ZHubLanguage.text("Mouse button"),
                                current: current.code == 2 ? ZHubLanguage.text("Right") : ZHubLanguage.text("Left"),
                                options: [(ZHubLanguage.text("Left"), Int32(1)), (ZHubLanguage.text("Right"), Int32(2))]) {
                [weak self] code in
                var updated = action.get()
                updated.code = code
                action.set(updated)
                self?.buildPage()
            })
        case .wheel:
            rows.append(menuRow(ZHubLanguage.text("Scroll"),
                                current: current.code < 0 ? ZHubLanguage.text("Down") : ZHubLanguage.text("Up"),
                                options: [(ZHubLanguage.text("Up"), Int32(1)), (ZHubLanguage.text("Down"), Int32(-1))]) {
                [weak self] code in
                var updated = action.get()
                updated.code = code
                action.set(updated)
                self?.buildPage()
            })
        case .none, .skip, .menu, .toggleTouch, .toggleCursor, .screenshot:
            break
        }
        if [ZPadAction.Kind.key, .combination, .mouse, .joyButton, .skip].contains(current.kind) {
            rows.append(switchRow(ZHubLanguage.text("Latch on press"), isOn: current.toggle) { [weak self] on in
                var updated = action.get()
                updated.toggle = on
                action.set(updated)
                self?.buildPage()
            })
        }
        return rows
    }

    // MARK: row builders

    private func switchRow(_ title: String, isOn: Bool, change: @escaping (Bool) -> Void) -> UIView {
        let toggle = UISwitch()
        toggle.isOn = isOn
        toggle.onTintColor = ZPanelUI.ink
        let handler = SwitchHandler(change)
        switchHandlers.append(handler)
        toggle.addTarget(handler, action: #selector(SwitchHandler.changed(_:)), for: .valueChanged)
        return ZPanelRow(title, control: toggle)
    }

    private var switchHandlers: [SwitchHandler] = []

    private func sliderRow(_ title: String, value: Double, range: ClosedRange<Double>,
                           change: @escaping (Double) -> Void) -> UIView {
        let label = UILabel()
        label.font = ZPanelUI.monoFont
        label.textColor = ZPanelUI.inkSecondary
        label.text = String(format: "%.2f", value)
        let slider = UISlider()
        slider.minimumValue = Float(range.lowerBound)
        slider.maximumValue = Float(range.upperBound)
        slider.value = Float(value)
        slider.minimumTrackTintColor = ZPanelUI.ink
        slider.maximumTrackTintColor = ZPanelUI.inkCaption
        let handler = SliderHandler { newValue in
            label.text = String(format: "%.2f", newValue)
            change(newValue)
        }
        sliderHandlers.append(handler)
        slider.addTarget(handler, action: #selector(SliderHandler.changed(_:)), for: .valueChanged)
        let header = ZPanelRow(title, control: label)
        header.backgroundColor = .clear
        let container = UIStackView(arrangedSubviews: [header, slider])
        container.axis = .vertical
        container.spacing = 6
        container.translatesAutoresizingMaskIntoConstraints = false
        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false
        wrapper.backgroundColor = ZPanelUI.rowFill
        wrapper.layer.cornerRadius = ZPanelUI.radius
        wrapper.layer.cornerCurve = .continuous
        wrapper.addSubview(container)
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            container.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 2),
            container.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -6)
        ])
        return wrapper
    }

    private var sliderHandlers: [SliderHandler] = []

    private func textRow(_ title: String, value: String, change: @escaping (String) -> Void) -> UIView {
        let field = UITextField()
        field.text = value
        field.font = ZPanelUI.monoFont
        field.textColor = ZPanelUI.ink
        field.backgroundColor = ZPanelUI.fieldFill
        field.layer.cornerRadius = ZPanelUI.radius
        field.layer.cornerCurve = .continuous
        field.translatesAutoresizingMaskIntoConstraints = false
        field.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let handler = TextHandler(change)
        textHandlers.append(handler)
        field.addTarget(handler, action: #selector(TextHandler.changed(_:)), for: .editingChanged)
        return ZPanelStackRow(title, control: field, caption: true)
    }

    private var textHandlers: [TextHandler] = []

    private func stepperRow(_ title: String, value: Int, range: ClosedRange<Int>,
                            change: @escaping (Int) -> Void) -> UIView {
        let stepper = UIStepper()
        stepper.minimumValue = Double(range.lowerBound)
        stepper.maximumValue = Double(range.upperBound)
        stepper.value = Double(value)
        stepper.tintColor = ZPanelUI.ink
        let handler = StepperHandler(change)
        stepperHandlers.append(handler)
        stepper.addTarget(handler, action: #selector(StepperHandler.changed(_:)), for: .valueChanged)
        return ZPanelRow(title, control: stepper)
    }

    private var stepperHandlers: [StepperHandler] = []

    private func menuRow<T>(_ title: String, current: String, options: [(String, T)],
                           change: @escaping (T) -> Void) -> UIView {
        let button = UIButton(type: .system)
        button.setTitle(current, for: .normal)
        button.titleLabel?.font = ZPanelUI.valueFont
        button.setTitleColor(ZPanelUI.inkSecondary, for: .normal)
        button.showsMenuAsPrimaryAction = true
        let handler = MenuHandler(change)
        menuHandlers.append(handler)
        button.menu = UIMenu(children: options.map { option in
            UIAction(title: option.0) { _ in handler.call(option.1) }
        })
        return ZPanelRow(title, control: button)
    }

    private var menuHandlers: [Any] = []

    private func actionRow(_ title: String, destructive: Bool = false,
                           action: @escaping () -> Void) -> ZPanelActionRow {
        let row = ZPanelActionRow(title, destructive: destructive)
        let handler = ActionHandler(action)
        actionHandlers.append(handler)
        row.addTarget(handler, action: #selector(ActionHandler.fired), for: .touchUpInside)
        return row
    }

    private var actionHandlers: [ActionHandler] = []
}

/// A tiny get/set pair so the row builders can read and write a model value without SwiftUI bindings.
struct Binding2<Value> {
    let get: () -> Value
    let set: (Value) -> Void
}

final class SwitchHandler: NSObject {
    private let change: (Bool) -> Void
    init(_ change: @escaping (Bool) -> Void) { self.change = change }
    @objc func changed(_ sender: UISwitch) { change(sender.isOn) }
}

final class SliderHandler: NSObject {
    private let change: (Double) -> Void
    init(_ change: @escaping (Double) -> Void) { self.change = change }
    @objc func changed(_ sender: UISlider) { change(Double(sender.value)) }
}

final class TextHandler: NSObject {
    private let change: (String) -> Void
    init(_ change: @escaping (String) -> Void) { self.change = change }
    @objc func changed(_ sender: UITextField) { change(sender.text ?? "") }
}

final class StepperHandler: NSObject {
    private let change: (Int) -> Void
    init(_ change: @escaping (Int) -> Void) { self.change = change }
    @objc func changed(_ sender: UIStepper) { change(Int(sender.value)) }
}

final class MenuHandler<Value>: NSObject {
    private let change: (Value) -> Void
    init(_ change: @escaping (Value) -> Void) { self.change = change }
    func call(_ value: Value) { change(value) }
}

final class ActionHandler: NSObject {
    private let action: () -> Void
    init(_ action: @escaping () -> Void) { self.action = action }
    @objc func fired() { action() }
}

// MARK: - The drag-editable key layout (native)

/// The 180 pt canvas: tap selects, dragging moves, clamped to 0.05…0.95 / 0.08…0.92 — the same interaction the SwiftUI
/// preview had, now as plain UIKit.
final class ZPadPreviewView: UIView {
    var controls: [ZPadControl] = [] { didSet { reload() } }
    var selected: UUID?
    var onSelect: ((UUID) -> Void)?
    var onMove: ((UUID, Double, Double) -> Void)?

    private var buttons: [UUID: UILabel] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ZGlass.rowTint
        layer.cornerRadius = ZPanelUI.radius
        layer.cornerCurve = .continuous
        heightAnchor.constraint(equalToConstant: 180).isActive = true
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        addGestureRecognizer(pan)
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutButtons()
    }

    func reload() {
        for (id, view) in buttons where !controls.contains(where: { $0.id == id }) {
            view.removeFromSuperview()
            buttons[id] = nil
        }
        for control in controls where buttons[control.id] == nil {
            let label = UILabel()
            label.text = control.title
            label.font = UIFont.systemFont(ofSize: 11, weight: .bold)
            label.textColor = ZPanelUI.ink
            label.textAlignment = .center
            label.isUserInteractionEnabled = false
            addSubview(label)
            buttons[control.id] = label
        }
        for control in controls { buttons[control.id]?.text = control.title }
        setNeedsLayout()
    }

    private func layoutButtons() {
        for control in controls {
            guard let label = buttons[control.id] else { continue }
            let size = 35 * control.scale
            label.frame = CGRect(x: control.x * bounds.width - size / 2,
                                 y: control.y * bounds.height - size / 2,
                                 width: size, height: size)
            label.backgroundColor = UIColor(red: 0.25, green: 0.32, blue: 0.71, alpha: control.opacity)
            label.layer.cornerRadius = control.shape == .square ? 5 : control.shape == .pill ? size / 2 : size / 2
            label.layer.masksToBounds = true
            label.layer.borderWidth = control.id == selected ? 2 : 0
            label.layer.borderColor = ZPanelUI.ink.cgColor
            label.alpha = control.visible ? 1 : 0.35
        }
    }

    private func control(at point: CGPoint) -> ZPadControl? {
        controls.reversed().first { control in
            let size = 35 * control.scale
            let frame = CGRect(x: control.x * bounds.width - size / 2, y: control.y * bounds.height - size / 2,
                               width: size, height: size)
            return frame.contains(point)
        }
    }

    @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
        let point = recognizer.location(in: self)
        guard let control = control(at: point) else { return }
        selected = control.id
        onSelect?(control.id)
        layoutButtons()
    }

    @objc private func panned(_ recognizer: UIPanGestureRecognizer) {
        let point = recognizer.location(in: self)
        switch recognizer.state {
        case .began:
            guard let control = control(at: point) else { return }
            selected = control.id
            onSelect?(control.id)
            layoutButtons()
        case .changed:
            guard let id = selected else { return }
            let x = min(0.95, max(0.05, Double(point.x / max(1, bounds.width))))
            let y = min(0.92, max(0.08, Double(point.y / max(1, bounds.height))))
            onMove?(id, x, y)
        default:
            break
        }
    }
}
