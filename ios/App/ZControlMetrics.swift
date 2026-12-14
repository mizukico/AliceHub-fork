import Foundation
import CoreGraphics

/// The control layer's geometry, free of UIKit so it can be checked by a unit test on any platform.
///
/// Every value is written in the prototype's design space (1565 x 720). `scale` converts to screen points:
/// an iPhone reports 874 pt of width, and 874 / 1565 = 0.5585.
struct ZControlMetrics {
    /// The design canvas width every number below is relative to.
    static let designWidth: CGFloat = 1565
    static let designHeight: CGFloat = 720

    /// Screen width / design width. A portrait first frame must not be used — the game enters landscape and the
    /// chrome is rebuilt when the real width arrives.
    static func scale(forScreenWidth width: CGFloat) -> CGFloat {
        width > 1 ? width / designWidth : 0.5585
    }

    let scale: CGFloat

    init(scale: CGFloat) { self.scale = scale }
    init(screenWidth: CGFloat) { scale = ZControlMetrics.scale(forScreenWidth: screenWidth) }

    func pt(_ design: CGFloat) -> CGFloat { design * scale }

    /// Values measured from the user's screen recording (1206 x 2622 at 3x = 874 x 402 pt). They are absolute points on
    /// that screen, so they only need the "other screen" factor, not the 1565 design factor.
    func measured(_ value: CGFloat) -> CGFloat { value * (scale * ZControlMetrics.designWidth / 874) }

    // ---- Measured on the device (AUDIT / recording) ------------------------------------------------------------
    var barThicknessMeasured: CGFloat { measured(6.0) }        // vertical bar 6.0 x 63.3
    var barLengthMeasured: CGFloat { measured(63.3) }
    var barRadiusMeasured: CGFloat { measured(3.0) }
    var barEdgeInset: CGFloat { measured(2.0) }               // 2 pt from the physical screen edge
    var barHorizontalLength: CGFloat { measured(73.3) }       // same control rotated on the top edge
    var barHorizontalThickness: CGFloat { measured(7.0) }

    var panelWidthMeasured: CGFloat { measured(330.3) }
    var panelHeightMeasured: CGFloat { measured(357.7) }      // fixed height, the content scrolls inside
    var panelRadiusMeasured: CGFloat { measured(17.3) }
    var panelPaddingMeasured: CGFloat { measured(12.3) }
    var panelTitleFont: CGFloat { measured(20.5) }            // cap height 15.3 pt
    var panelSectionFont: CGFloat { measured(13.5) }          // cap height 10.7 pt
    var panelCloseGlyph: CGFloat { measured(24.0) }           // visual; the target stays 44

    var keyboardRowWidth: CGFloat { measured(303.3) }
    var keyboardRowHeight: CGFloat { measured(44.0) }
    var keyboardRowRadius: CGFloat { measured(6.3) }
    var dpadButtonWidth: CGFloat { measured(48.0) }
    var dpadButtonHeight: CGFloat { measured(44.0) }
    var dpadGap: CGFloat { measured(5.0) }
    var actionButtonWidth: CGFloat { measured(96.3) }
    var actionButtonHeight: CGFloat { measured(42.0) }
    var actionGap: CGFloat { measured(8.0) }

    /// Idle opacity of the bar, measured at 0.17-0.20 (adjustable 20%-100%).
    static let barIdleOpacity: CGFloat = 0.20
    /// The guide capsule and its menu keep the denser glass: they must never inherit the bar's 0.20.
    static let capsuleOpacity: CGFloat = 0.55
    /// Pressed scale, measured at 0.923 and reached within one frame; no brightness change.
    static let pressedScale: CGFloat = 0.923
    static let pressDuration: TimeInterval = 0.03
    /// The palette opens with a 0.06 s fade only: no movement, no scale.
    static let panelFadeDuration: TimeInterval = 0.06

    // Side bar
    var barWidth: CGFloat { pt(9) }                 // 5.0
    var barWidthExpanded: CGFloat { pt(22) }        // 12.3
    var barLength: CGFloat { pt(113) }              // 63.1
    var barRadius: CGFloat { pt(4.5) }              // 2.5
    var barRadiusExpanded: CGFloat { pt(11) }       // 6.1
    var barMargin: CGFloat { pt(16) }               // 8.9

    // The two columns
    var roundButton: CGFloat { pt(72) }             // 40.2
    var roundRadius: CGFloat { pt(21) }             // 11.7
    var roundSpacing: CGFloat { pt(12) }            // 6.7
    var expandedGap: CGFloat { pt(12) }             // 6.7

    // Long-press menu
    // Long-press menu, measured from screenshot #1: 252 x 263 card, 16 pt radius, 40 pt rows.
    var menuWidthMin: CGFloat { measured(246.7) }
    var menuWidthMax: CGFloat { measured(246.7) }
    var menuRowHeight: CGFloat { measured(41.7) }
    var menuRadius: CGFloat { measured(16.0) }
    var menuPadding: CGFloat { measured(10.0) }
    var menuTitleSize: CGFloat { measured(20.0) }

    // Control panel
    var panelWidth: CGFloat { pt(704) }             // 393.1
    var panelRadius: CGFloat { pt(28) }             // 15.6
    var panelPadding: CGFloat { pt(18) }            // 10.1
    var panelTitleSize: CGFloat { pt(22) }          // 12.3
    var sectionTitleSize: CGFloat { pt(15) }        // 8.4
    var buttonTitleSize: CGFloat { pt(17) }         // 9.5
    var cellWidth: CGFloat { pt(210) }              // 117.3
    var cellHeight: CGFloat { pt(70) }              // 39.1
    var cellRadius: CGFloat { pt(15) }              // 8.4
    var cellGap: CGFloat { pt(10) }                 // 5.6
    var gridColumns: Int { 3 }
    var padWidth: CGFloat { pt(84) }                // 46.9
    var padHeight: CGFloat { pt(70) }               // 39.1

    // Guide
    var guideWidth: CGFloat { pt(620) }             // 346.3
    var guideHeight: CGFloat { pt(500) }            // 279.2
    var guideRadius: CGFloat { pt(22) }             // 12.3
    var guideHeader: CGFloat { pt(40) }             // 22.3
    // The guide capsule is the same floating control as the collapsed gamepad icon: one 52 pt squircle with one
    // radius, so the two never drift apart again (they were 32.4 x 53.6 at 16.2 against a 52 pt icon at 22.7).
    var capsuleWidth: CGFloat { floatingSquareSize }
    var capsuleHeight: CGFloat { floatingSquareSize }
    var capsuleRadius: CGFloat { expandRadius }

    /// The bottom safe-area inset a page sheet has in landscape (the home indicator): measured 20.1-20.2 pt on an
    /// 874 x 402 screen. The sheet's own view is the full 402 pt; the card is pinned to the safe area, so the height it
    /// can use is screen - this. The sheet warm-up lays the card out against that usable height, and
    /// `[ZPerf] sheet height want/got` checks the assumption on every acceptance run.
    var sheetTopInset: CGFloat { measured(20.2) }

    /// A hairline is impossible to hit; every control gets at least this touch band.
    static let minimumHit: CGFloat = 44

    /// Where a vertically docked bar starts: margin + offset x (height - length - 2 x margin). On a 874 x 402 screen the
    /// default offset (0.5) gives 169.4 pt, which is the prototype's bar top.
    func barTop(offset: CGFloat, screenHeight: CGFloat) -> CGFloat {
        // Same geometry the layout uses: 2 pt inset and the 64.3 pt collapsed length, so the default offset 0.2646 gives
        // exactly ZS's 90.3 pt top (#W513 3).
        let along = max(0, screenHeight - collapsedSideLength - barEdgeInset * 2)
        return barEdgeInset + along * min(1, max(0, offset))
    }

    /// Where a horizontally docked bar starts (left/top/bottom edges).
    func barLeft(offset: CGFloat, screenWidth: CGFloat) -> CGFloat {
        let along = max(0, screenWidth - collapsedSideLength - barEdgeInset * 2)
        return barEdgeInset + along * min(1, max(0, offset))
    }

    /// Start-snapshot accounting for a drag: the view origin for a finger translation, clamped to the screen. The delta
    /// is 1:1 with the finger — no scale, no offset — so a 100 pt drag moves the view 100 pt (#W484).
    func draggedOrigin(start: CGPoint, translation: CGPoint, size: CGSize, screen: CGRect) -> CGPoint {
        clampedFloatingOrigin(CGPoint(x: start.x + translation.x, y: start.y + translation.y),
                              size: size, screen: screen)
    }

    /// Where any draggable floating control (the collapsed icon, the guide capsule) may sit: on the physical screen,
    /// inset by the bar's edge inset — never the safe area, which used to leave dead strips at the edges — and clamped
    /// on every drag sample, so it cannot be dragged out and only snapped back on release. One pure function for both
    /// surfaces, so their rules cannot drift apart.
    func clampedFloatingOrigin(_ origin: CGPoint, size: CGSize, screen: CGRect) -> CGPoint {
        let area = screen.insetBy(dx: barEdgeInset, dy: barEdgeInset)
        let maxX = max(area.minX, area.maxX - size.width)
        let maxY = max(area.minY, area.maxY - size.height)
        return CGPoint(x: min(max(area.minX, origin.x), maxX),
                       y: min(max(area.minY, origin.y), maxY))
    }

    /// The 44 pt touch band around a hairline bar, whichever way it lies.
    func hitBand(barFrame: CGRect, horizontal: Bool) -> CGRect {
        let band = ZControlMetrics.minimumHit
        if horizontal {
            return CGRect(x: barFrame.minX, y: barFrame.midY - band / 2, width: barFrame.width, height: band)
        }
        return CGRect(x: barFrame.midX - band / 2, y: barFrame.minY, width: band, height: barFrame.height)
    }

    /// Which column sits where: the exit column (4) is nearest the bar, the control column (3) beyond it.
    func columnX(side: String, blockX: CGFloat, blockWidth: CGFloat, columnWidth: CGFloat, gap: CGFloat)
        -> (control: CGFloat, exit: CGFloat) {
        let barOnRight = (side == "left" || side == "down")
        if barOnRight {
            return (control: blockX, exit: blockX + columnWidth + gap)
        }
        return (exit: blockX, control: blockX + columnWidth + gap)
    }

    // The floating form opens as one row of seven buttons (#W316): collapse, exit, fast-forward, right click,
    // keyboard, settings, modifier. Design values: 72 pt squares, 14 pt apart, 20 pt from the left edge, row bottom
    // 23 pt above the screen bottom.
    var floatingButtonSize: CGFloat { pt(72) }        // 40.2
    var floatingSpacing: CGFloat { pt(14) }           // 7.8
    var floatingLeading: CGFloat { pt(20) }           // 11.2
    var floatingBottomInset: CGFloat { pt(23) }       // 12.8

    // Collapsed: a thin capsule with no glyph at all. 6.0 x 64.0 docked, 7.0 x 74.0 floating (#W358). The 74 is the
    // floating value and possibly just the pressed (grown) state — to be checked against the next recording.
    var collapsedSideWidth: CGFloat { measured(6.0) }
    var collapsedSideLength: CGFloat { measured(64.3) }
    // ZS screenshot #2: the floating collapsed form is a 52 x 52 rounded square with a gamepad glyph.
    var floatingSquareSize: CGFloat { measured(52.0) }
    var floatingDefaultOrigin: CGPoint { CGPoint(x: measured(76.0), y: measured(314.7)) }

    // Long press: the capsule grows to 1.16x over 1.06 s, then slides 56 pt aside in ~250 ms to clear the menu.
    static let longPressDuration: TimeInterval = 1.06
    static let longPressScale: CGFloat = 1.16
    var longPressSlide: CGFloat { measured(56.0) }
    static let longPressSlideDuration: TimeInterval = 0.25

    // The expanded form, measured from ZScripter: 52 pt squircles (radius 22.7 = 0.44 of the side), 60.3 pt pitch
    // (52 + 8.3 gap), the whole cluster 78 pt in from the right edge, and a 22.0 x 111.3 handle beside it.
    var expandButton: CGFloat { measured(52.0) }
    var expandRadius: CGFloat { measured(22.7) }
    var expandPitch: CGFloat { measured(60.0) }
    var expandGap: CGFloat { measured(8.0) }
    var expandColumnGap: CGFloat { measured(8.0) }   // ZS 8.0 (review's 8.3 is within 0.5)
    var expandLeftOffset: CGFloat { measured(30.0) }
    var expandHandleGap: CGFloat { measured(11.0) }
    var expandHandleRightInset: CGFloat { measured(77.0) }
    var expandTop: CGFloat { measured(12.0) }
    // Top/bottom docked form, measured from the new recording (#W522): the handle lies horizontally, the buttons open as
    // two rows of 4 + 3 with the second row offset half a button, 58.2 pt apart.
    var handleHorizontalWidth: CGFloat { measured(112.0) }
    var handleHorizontalHeight: CGFloat { measured(22.3) }
    var handleEdgeInset: CGFloat { measured(15.3) }
    var rowOneY: CGFloat { measured(75.0) }
    var rowTwoY: CGFloat { measured(133.2) }
    var rowPitchX: CGFloat { measured(60.3) }
    var rowOffsetX: CGFloat { measured(30.0) }

    // Motion, measured: the column grows from 0.77 to 1.0 with a fade over 166.6 ms, ease-out, all seven together.
    static let expandAnimationDuration: TimeInterval = 0.1666
    static let expandScaleFrom: CGFloat = 0.77
    // The side bar's default opacity is 70% (20% is the idle lower bound of the adjustable range).
    static let barDefaultOpacity: CGFloat = 0.70

    /// ZS measures the first right-column button at y=12 with the bar top at 90.3; centring the 232 pt column on the
    /// bar would give 6.45, so the measured 12 is used (screenshot wins, #W513).
    var panelRightEdge: CGFloat { measured(800.0) }
    var panelTop: CGFloat { measured(12.0) }
    var expandClusterRightInset: CGFloat { measured(77.0) }
    var handleWidth: CGFloat { measured(22.0) }
    var handleHeight: CGFloat { measured(110.7) }
    var handleRadius: CGFloat { handleWidth / 2 }

    /// Seven 52 pt buttons at 60.3 pitch need 413.8 pt, which does not fit a 402 pt screen. The pitch is reduced just
    /// enough to keep every button inside the screen with an 8 pt margin, so nothing is ever out of reach (#W367 P1-2).
    func effectivePitch(screenHeight: CGFloat) -> CGFloat {
        let inset = measured(8.0)
        let available = screenHeight - inset * 2 - expandButton
        // Never below the button size (that would overlap), never above the measured pitch.
        let fit = max(expandButton, available / 6)
        return min(expandPitch, fit)
    }

    /// The expanded column is horizontal only when a docked bar sits on the top or bottom edge. Everything else — a
    /// right/left dock and every floating form — is a vertical column. Pure so the unit test can assert it.
    func columnIsHorizontal(form: String, edge: String) -> Bool {
        form == "sidebar" && (edge == "top" || edge == "bottom")
    }

    /// The seven frames of the legacy single column, top to bottom (the live docked layout is two columns of four; this
    /// one still positions the stack during a drag). The expanded cluster as measured: the button column, and the
    /// 22 x 111.3 handle 11.7 pt to its right with its own right edge 76.7 pt in from the screen edge. Both are vertically
    /// centred on each other.
    func expandedCluster(screenWidth: CGFloat, screenHeight: CGFloat) -> (buttons: [CGRect], handle: CGRect) {
        let size = expandButton
        let pitch = effectivePitch(screenHeight: screenHeight)
        let total = pitch * 6 + size
        let top = max(measured(8.0), (screenHeight - total) / 2)
        let handleX = screenWidth - measured(76.7) - handleWidth
        let buttonsX = handleX - measured(11.7) - size
        let buttons = (0..<7).map { index in
            CGRect(x: buttonsX, y: top + CGFloat(index) * pitch, width: size, height: size)
        }
        // Measured: the handle is centred on the column, not on the screen (the column can be slightly taller than a
        // 402 pt screen, in which case both are clamped to the top together and stay aligned).
        let columnCentre = top + total / 2
        let handleY = min(max(0, columnCentre - handleHeight / 2), max(0, screenHeight - handleHeight))
        let handle = CGRect(x: handleX, y: handleY, width: handleWidth, height: handleHeight)
        return (buttons, handle)
    }

    /// The handle that replaces the bar while the column is open: 22 x 110.7 with its right edge 77 pt in from the
    /// screen, vertically centred on the four-button column (which starts at y=12).
    func handleFrame(screenWidth: CGFloat, screenHeight: CGFloat, mirrored: Bool = false) -> CGRect {
        let columnHeight = expandButton * 4 + expandGap * 3
        let centre = expandTop + columnHeight / 2
        let y = min(max(0, centre - handleHeight / 2), max(0, screenHeight - handleHeight))
        let x = mirrored ? expandHandleRightInset : screenWidth - expandHandleRightInset - handleWidth
        return CGRect(x: x, y: y, width: handleWidth, height: handleHeight)
    }

    /// The floating form opened: a horizontal row of nine (the `<` handle plus the eight buttons), 52 pt each with a
    /// 56.5 pt centre spacing, sitting on the floating icon's line.
    func floatingRowFrames(screenWidth: CGFloat, screenHeight: CGFloat, iconOrigin: CGPoint) -> [CGRect] {
        let size = expandButton
        let spacing = measured(56.5)
        let y = min(max(measured(8.0), iconOrigin.y), max(measured(8.0), screenHeight - measured(8.0) - size))
        let total = spacing * 8 + size
        let x = min(max(measured(8.0), iconOrigin.x), max(measured(8.0), screenWidth - measured(8.0) - total))
        return (0..<9).map { index in
            CGRect(x: x + CGFloat(index) * spacing, y: y, width: size, height: size)
        }
    }

    /// The docked expanded form is two columns, as in the approved prototype: the right column (exit, session log,
    /// fast-forward, right click) nearest the handle, the left column (settings, modifier, guide) beside it. Rows are
    /// the pitch that fits, columns 47.7 pt apart (measured), both columns vertically centred on the cluster. Since
    /// 2026-12-07 both columns hold four: the guide entry is the eighth button, last in reading order.
    func twoColumnFrames(screenWidth: CGFloat, screenHeight: CGFloat, mirrored: Bool = false)
        -> (left: [CGRect], right: [CGRect]) {
        let size = expandButton
        let pitch = expandPitch
        let handleX = screenWidth - expandHandleRightInset - handleWidth
        let rightX = handleX - expandHandleGap - size
        let leftX = rightX - expandColumnGap - size
        func column(_ count: Int, x: CGFloat, y: CGFloat) -> [CGRect] {
            (0..<count).map { index in
                CGRect(x: x, y: y + CGFloat(index) * pitch, width: size, height: size)
            }
        }
        let left = column(4, x: leftX, y: expandTop + expandLeftOffset)
        let right = column(4, x: rightX, y: expandTop)
        guard mirrored else { return (left, right) }
        // A bar docked on the left edge flips the whole cluster: the handle is on the left and the columns mirror with it.
        func flip(_ rect: CGRect) -> CGRect {
            CGRect(x: screenWidth - rect.maxX, y: rect.minY, width: rect.width, height: rect.height)
        }
        return (left.map(flip), right.map(flip))
    }

    /// The two rows a top/bottom docked bar opens into: the row nearer the edge (4) and the row inside it (4). The four
    /// buttons per row keep the measured 60.3 pitch and the rows keep their measured 58.2 pt vertical distance and 30 pt
    /// horizontal stagger. The ZS recording only had 4+3 at absolute x (413.5 / 443.1); with eight buttons the pair is
    /// centred on the screen instead, so both outer margins match (2026-12-07).
    /// The bottom edge mirrors it vertically.
    func twoRowFrames(screenWidth: CGFloat, screenHeight: CGFloat, fromTop: Bool)
        -> (left: [CGRect], right: [CGRect]) {
        let size = expandButton
        let pitch = rowPitchX
        let stagger = expandLeftOffset
        let rowSpan = pitch * 3 + size
        // Centre the pair (stagger + one row), which leaves each row half a stagger off centre — the only way to keep the
        // measured 30 pt stagger and still be symmetric against both edges.
        let start = max(measured(8.0), (screenWidth - rowSpan - stagger) / 2)
        let topRow = (0..<4).map { index in
            CGRect(x: start + CGFloat(index) * pitch, y: rowOneY, width: size, height: size)
        }
        let bottomRow = (0..<4).map { index in
            CGRect(x: start + stagger + CGFloat(index) * pitch, y: rowTwoY, width: size, height: size)
        }
        guard fromTop else {
            func flip(_ rect: CGRect) -> CGRect {
                CGRect(x: rect.minX, y: screenHeight - rect.maxY, width: rect.width, height: rect.height)
            }
            return (bottomRow.map(flip), topRow.map(flip))
        }
        return (bottomRow, topRow)
    }

    /// The floating row after the handle, in the ZS order: power / rewind / running figure / right click / session /
    /// sliders / bug. The gamepad slot is gone (#W681). ZS's running figure has no counterpart here yet, so it is bound
    /// to the keep-fast-forward action for now.
    /// The ZS glyph for every slot, used by both the side column and the floating row so the two look the same (#W1165 1).
    /// 2026-12-07 (user): the session-log slot takes the old rewind glyph, and the fast-forward slot takes a running
    /// figure so it reads as "skip".
    static let icons: [String: String] = [
        "exit": "power",
        "session": "backward.end.fill",
        "fast-forward": "figure.run",
        "right-click": "cursorarrow.click",
        "settings": "slider.horizontal.3",
        "gamepad": "gamecontroller",
        "modifier": "ladybug.fill",
        // The guide entry (2026-12-07): the same glyph the collapsed guide capsule wears, so the two read as one feature.
        "guide": "book.closed"
    ]

    /// The floating row: the same eight slots as the docked columns, same icons and same order, guide last (#W1165 1).
    static let floatingRow: [(id: String, symbol: String, title: String)] = [
        ("exit", icons["exit"] ?? "power", "Exit game"),
        ("session", icons["session"] ?? "square.grid.2x2", "Open session log"),
        ("fast-forward", icons["fast-forward"] ?? "backward.end.fill", "Keep fast-forward"),
        ("right-click", icons["right-click"] ?? "cursorarrow.click", "Right click"),
        ("settings", icons["settings"] ?? "slider.horizontal.3", "Game settings"),
        ("gamepad", icons["gamepad"] ?? "gamecontroller", "Gamepad and touch controls"),
        ("modifier", icons["modifier"] ?? "ladybug.fill", "Modifier"),
        ("guide", icons["guide"] ?? "book.closed", "Guide")
    ]

    /// The snap's measured remaining distance per frame (133.7 pt over 14 frames at ~31 fps), used by table lookup.
    static let snapTable: [CGFloat] = [108.0, 83.4, 62.0, 45.0, 31.4, 21.0, 13.7, 8.7, 5.0, 3.0, 1.7, 0.7, 0.4, 0.0]

    /// The handle for a bar docked on the top or bottom edge: 112 x 22.3, horizontally centred, 15.3 pt from that edge.
    func horizontalHandleFrame(screenWidth: CGFloat, screenHeight: CGFloat, fromTop: Bool) -> CGRect {
        let y = fromTop ? handleEdgeInset : screenHeight - handleEdgeInset - handleHorizontalHeight
        return CGRect(x: (screenWidth - handleHorizontalWidth) / 2, y: y,
                      width: handleHorizontalWidth, height: handleHorizontalHeight)
    }

    /// The cluster for a bar docked on the top or bottom edge: the same eight buttons, laid out as a horizontal
    /// row at the same pitch, inset so the row keeps 78 pt from that edge (#W360 B7).
    func horizontalCluster(screenWidth: CGFloat, screenHeight: CGFloat, fromTop: Bool)
        -> (buttons: [CGRect], handle: CGRect) {
        let size = expandButton
        let pitch = expandPitch
        let total = pitch * 7 + size
        let left = max(0, (screenWidth - total) / 2)
        let y = fromTop ? measured(78.0) : max(0, screenHeight - measured(78.0) - size)
        let buttons = (0..<8).map { index in
            CGRect(x: left + CGFloat(index) * pitch, y: y, width: size, height: size)
        }
        // The handle lies on its side to the right of the row, vertically centred on it.
        let handleX = min(screenWidth - handleHeight - measured(11.7), left + total + measured(11.7))
        let handleY = y + (size - handleWidth) / 2
        let handle = CGRect(x: handleX, y: handleY, width: handleHeight, height: handleWidth)
        return (buttons, handle)
    }

    /// The same cluster mirrored for a bar docked on the left edge.
    func expandedCluster(screenWidth: CGFloat, screenHeight: CGFloat, mirrored: Bool)
        -> (buttons: [CGRect], handle: CGRect) {
        let cluster = expandedCluster(screenWidth: screenWidth, screenHeight: screenHeight)
        guard mirrored else { return cluster }
        func mirror(_ rect: CGRect) -> CGRect {
            CGRect(x: screenWidth - rect.maxX, y: rect.minY, width: rect.width, height: rect.height)
        }
        return (cluster.buttons.map(mirror), mirror(cluster.handle))
    }

    /// The guide's side panel: 41% of the screen, flush to the physical right edge.
    func guideSideWidth(screenWidth: CGFloat) -> CGFloat {
        max(300, min(screenWidth * 0.41, screenWidth * 0.50))
    }

    /// The guide capsule's default place: the opposite side of the bar, at the prototype's (11.2, 215) on 874 x 402.
    func capsuleOrigin(barOnLeft: Bool, screenWidth: CGFloat, screenHeight: CGFloat) -> CGPoint {
        let x = barOnLeft ? screenWidth - capsuleWidth - pt(20) : pt(20)
        return CGPoint(x: x, y: pt(385))
    }
}
